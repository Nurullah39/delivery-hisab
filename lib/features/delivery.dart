import 'package:flutter/material.dart';

import '../core/bangla.dart';
import '../core/theme.dart';
import '../data/backup.dart';
import '../data/database.dart';
import '../data/logic.dart';
import '../data/models.dart';
import 'widgets.dart';

/// ডেলিভারি মডিউল: আজ, অর্ডার তালিকা, ম্যান খাতা, রিপোর্ট।
class DeliveryScreen extends StatefulWidget {
  const DeliveryScreen({super.key, this.onChanged});
  final VoidCallback? onChanged;

  @override
  State<DeliveryScreen> createState() => _DeliveryScreenState();
}

class _DeliveryScreenState extends State<DeliveryScreen> {
  List<DeliveryMan> _men = [];
  List<DeliveryOrder> _orders = [];
  List<Settlement> _settlements = [];
  bool _loading = true;
  DateTime _day = DateTime.now();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = AppDatabase.instance;
    final men = await db.deliveryMen();
    final orders = await db.orders();
    final settlements = await db.settlements();
    if (mounted) {
      setState(() {
        _men = men;
        _orders = orders;
        _settlements = settlements;
        _loading = false;
      });
    }
  }

  DeliveryMan? _man(int id) {
    for (final m in _men) {
      if (m.id == id) return m;
    }
    return null;
  }

  int _balance(int manId) => manBalancePoisha(
        orders: _orders.where((o) => o.manId == manId).toList(),
        settlements: _settlements.where((s) => s.manId == manId).toList(),
      );

  Future<void> _openOrderForm({DeliveryOrder? order}) async {
    if (_men.isEmpty) {
      showSnack(context, 'আগে ডেলিভারি ম্যান যোগ করুন');
      await _openMenSettings();
      return;
    }
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
          builder: (_) => OrderFormScreen(men: _men, order: order)),
    );
    if (saved == true) {
      await _load();
      widget.onChanged?.call();
    }
  }

  Future<void> _openMenSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MenSettingsScreen()),
    );
    await _load();
  }

  Widget _summaryCard(List<DeliveryOrder> orders, String title) {
    final collection =
        orders.fold(0, (s, o) => s + o.collectionPoisha);
    final pay = orders.fold(0, (s, o) => s + o.restaurantTotalPoisha);
    final charge = orders.fold(0, (s, o) => s + o.chargePoisha);
    final profit = orders.fold(0, (s, o) => s + o.profitPoisha);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$title · ${toBanglaDigits('${orders.length}')}টি অর্ডার',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Row(children: [
              StatBox(label: 'কালেকশন', poisha: collection),
              StatBox(label: 'রেস্ট. পে', poisha: pay),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              StatBox(label: 'চার্জ', poisha: charge),
              StatBox(
                label: 'লাভ',
                poisha: profit,
                color: profit >= 0 ? AppColors.income : AppColors.expense,
              ),
            ]),
            if (orders.isNotEmpty)
              Text('গড় লাভ/অর্ডার ${formatTaka(profit ~/ orders.length)}'),
          ],
        ),
      ),
    );
  }

  Widget _orderCard(DeliveryOrder order) {
    final man = _man(order.manId);
    return Card(
      child: ListTile(
        title: Row(
          children: [
            if (man != null)
              NameTag(name: man.name, colorIndex: man.colorIndex),
            const SizedBox(width: 8),
            Expanded(child: Text(order.place)),
            Text(
              formatTaka(order.profitPoisha, sign: true),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: order.profitPoisha >= 0
                    ? AppColors.income
                    : AppColors.expense,
              ),
            ),
          ],
        ),
        subtitle: Text(
            'কালেকশন ${formatTaka(order.collectionPoisha)} · রেস্ট. পে ${formatTaka(order.restaurantTotalPoisha)} · চার্জ ${formatTaka(order.chargePoisha)}\n'
            '${order.pays.map((p) => '${p.restaurant} ${formatTaka(p.amountPoisha)} (${p.paidByMan ? 'ম্যান' : 'আমি'})').join(', ')}'
            '${order.note.isEmpty ? '' : '\n${order.note}'}'
            '\n${formatDate(order.date)}'),
        isThreeLine: true,
        onTap: () => _openOrderForm(order: order),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final dayOrders = _orders
        .where((o) =>
            o.date.year == _day.year &&
            o.date.month == _day.month &&
            o.date.day == _day.day)
        .toList();
    final filtered = _orders.where((o) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return o.place.toLowerCase().contains(q) ||
          o.note.toLowerCase().contains(q) ||
          o.pays.any((p) => p.restaurant.toLowerCase().contains(q));
    }).toList();

    return DefaultTabController(
      length: 4,
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: TabBar(
                  isScrollable: true,
                  tabs: [
                    Tab(text: 'আজ'),
                    Tab(text: 'তালিকা'),
                    Tab(text: 'ম্যান খাতা'),
                    Tab(text: 'রিপোর্ট'),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.settings),
                tooltip: 'ম্যান ও জায়গা সেটিংস',
                onPressed: _openMenSettings,
              ),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                // আজ
                ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left),
                          onPressed: () => setState(() =>
                              _day = _day.subtract(const Duration(days: 1))),
                        ),
                        TextButton(
                          onPressed: () async {
                            final picked = await pickDate(context, _day);
                            if (picked != null) setState(() => _day = picked);
                          },
                          child: Text(formatDate(_day)),
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right),
                          onPressed: () => setState(
                              () => _day = _day.add(const Duration(days: 1))),
                        ),
                      ],
                    ),
                    _summaryCard(dayOrders, 'দিনের হিসাব'),
                    const SizedBox(height: 8),
                    if (dayOrders.isEmpty)
                      const EmptyState(
                          icon: Icons.delivery_dining,
                          message: 'এই দিনে কোনো অর্ডার নেই। + বোতামে অর্ডার যোগ করুন।'),
                    for (final o in dayOrders) _orderCard(o),
                  ],
                ),
                // তালিকা
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: TextField(
                        decoration: const InputDecoration(
                          hintText: 'জায়গা, রেস্টুরেন্ট বা নোট দিয়ে খুঁজুন',
                          prefixIcon: Icon(Icons.search),
                          isDense: true,
                        ),
                        onChanged: (v) => setState(() => _query = v.trim()),
                      ),
                    ),
                    Expanded(
                      child: filtered.isEmpty
                          ? const EmptyState(
                              icon: Icons.list_alt,
                              message: 'কোনো অর্ডার নেই।')
                          : ListView.builder(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 0, 16, 96),
                              itemCount: filtered.length,
                              itemBuilder: (_, i) => _orderCard(filtered[i]),
                            ),
                    ),
                  ],
                ),
                // ম্যান খাতা
                _men.isEmpty
                    ? EmptyState(
                        icon: Icons.people,
                        message: 'কোনো ডেলিভারি ম্যান নেই। সেটিংস থেকে যোগ করুন।')
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                        children: [
                          for (final man in _men)
                            Card(
                              child: ListTile(
                                title: Row(children: [
                                  NameTag(
                                      name: man.name,
                                      colorIndex: man.colorIndex),
                                ]),
                                subtitle: Text(
                                    '${toBanglaDigits('${_orders.where((o) => o.manId == man.id).length}')}টি অর্ডার · '
                                    '${_balance(man.id!) > 0 ? 'আমাকে দেবে ${formatTaka(_balance(man.id!))}' : _balance(man.id!) < 0 ? 'আমি দেব ${formatTaka(-_balance(man.id!))}' : 'হিসাব সমান'}'),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () async {
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => ManDetailScreen(
                                          man: man,
                                          onChanged: widget.onChanged),
                                    ),
                                  );
                                  await _load();
                                },
                              ),
                            ),
                        ],
                      ),
                // রিপোর্ট
                _DeliveryReport(
                    men: _men, orders: _orders, summaryCard: _summaryCard),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DeliveryReport extends StatelessWidget {
  const _DeliveryReport({
    required this.men,
    required this.orders,
    required this.summaryCard,
  });
  final List<DeliveryMan> men;
  final List<DeliveryOrder> orders;
  final Widget Function(List<DeliveryOrder>, String) summaryCard;

  @override
  Widget build(BuildContext context) {
    final byRestaurant = <String, ({int count, int total})>{};
    final byPlace = <String, ({int count, int charge, int profit})>{};
    final byDay = <DateTime, ({int count, int profit})>{};
    for (final o in orders) {
      for (final p in o.pays) {
        final cur = byRestaurant[p.restaurant] ?? (count: 0, total: 0);
        byRestaurant[p.restaurant] =
            (count: cur.count + 1, total: cur.total + p.amountPoisha);
      }
      final place = byPlace[o.place] ?? (count: 0, charge: 0, profit: 0);
      byPlace[o.place] = (
        count: place.count + 1,
        charge: place.charge + o.chargePoisha,
        profit: place.profit + o.profitPoisha,
      );
      final day = DateTime(o.date.year, o.date.month, o.date.day);
      final d = byDay[day] ?? (count: 0, profit: 0);
      byDay[day] = (count: d.count + 1, profit: d.profit + o.profitPoisha);
    }
    final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));

    Widget section(String title, List<Widget> rows) => Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                if (rows.isEmpty) const Text('তথ্য নেই'),
                ...rows,
              ],
            ),
          ),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        summaryCard(orders, 'সব সময়ের হিসাব'),
        const SizedBox(height: 8),
        section('ম্যান অনুযায়ী', [
          for (final man in men)
            Builder(builder: (_) {
              final mine = orders.where((o) => o.manId == man.id).toList();
              final profit = mine.fold(0, (s, o) => s + o.profitPoisha);
              return ListTile(
                dense: true,
                title: Text(man.name),
                subtitle: Text(
                    '${toBanglaDigits('${mine.length}')}টি অর্ডার · লাভ ${formatTaka(profit)}'),
              );
            }),
        ]),
        const SizedBox(height: 8),
        section('রেস্টুরেন্ট অনুযায়ী', [
          for (final e in byRestaurant.entries)
            ListTile(
              dense: true,
              title: Text(e.key),
              subtitle: Text(
                  '${toBanglaDigits('${e.value.count}')}বার · মোট পে ${formatTaka(e.value.total)}'),
            ),
        ]),
        const SizedBox(height: 8),
        section('জায়গা অনুযায়ী', [
          for (final e in byPlace.entries)
            ListTile(
              dense: true,
              title: Text(e.key.isEmpty ? '(জায়গা নেই)' : e.key),
              subtitle: Text(
                  '${toBanglaDigits('${e.value.count}')}টি অর্ডার · চার্জ ${formatTaka(e.value.charge)} · লাভ ${formatTaka(e.value.profit)}'),
            ),
        ]),
        const SizedBox(height: 8),
        section('দিন অনুযায়ী', [
          for (final day in days)
            ListTile(
              dense: true,
              title: Text(formatDate(day)),
              subtitle: Text(
                  '${toBanglaDigits('${byDay[day]!.count}')}টি অর্ডার · লাভ ${formatTaka(byDay[day]!.profit)}'),
            ),
        ]),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => BackupService.shareDeliveryCsv(),
          icon: const Icon(Icons.table_chart),
          label: const Text('ডেলিভারি CSV রপ্তানি'),
        ),
      ],
    );
  }
}

class ManDetailScreen extends StatefulWidget {
  const ManDetailScreen({super.key, required this.man, this.onChanged});
  final DeliveryMan man;
  final VoidCallback? onChanged;

  @override
  State<ManDetailScreen> createState() => _ManDetailScreenState();
}

class _ManDetailScreenState extends State<ManDetailScreen> {
  List<DeliveryOrder> _orders = [];
  List<Settlement> _settlements = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = AppDatabase.instance;
    final orders = await db.orders(manId: widget.man.id);
    final settlements = await db.settlements(manId: widget.man.id);
    if (mounted) {
      setState(() {
        _orders = orders;
        _settlements = settlements;
        _loading = false;
      });
    }
  }

  Future<void> _addSettlement(bool isDeposit) async {
    final amountController = TextEditingController();
    final noteController = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isDeposit ? 'জমা নিলাম' : 'আমি দিলাম'),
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
    await AppDatabase.instance.addSettlement(Settlement(
      manId: widget.man.id!,
      isDeposit: isDeposit,
      amountPoisha: amount,
      date: DateTime.now(),
      note: noteController.text.trim(),
    ));
    await _load();
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final balance =
        manBalancePoisha(orders: _orders, settlements: _settlements);
    return Scaffold(
      appBar: AppBar(title: Text(widget.man.name)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          balance > 0
                              ? 'আমাকে দেবে ${formatTaka(balance)}'
                              : balance < 0
                                  ? 'আমি দেব ${formatTaka(-balance)}'
                                  : 'হিসাব সমান',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const Text(
                            'ব্যালেন্স = কালেকশন − ম্যানের দেওয়া রেস্ট. পে − চার্জ − জমা + আমি যা দিয়েছি'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _addSettlement(true),
                        icon: const Icon(Icons.arrow_downward),
                        label: const Text('জমা নিলাম'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _addSettlement(false),
                        icon: const Icon(Icons.arrow_upward),
                        label: const Text('আমি দিলাম'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text('জমা/পেমেন্ট',
                    style: Theme.of(context).textTheme.titleMedium),
                if (_settlements.isEmpty) const Text('কোনো জমা/পেমেন্ট নেই'),
                for (final s in _settlements)
                  Card(
                    child: ListTile(
                      title: Text(
                          '${s.isDeposit ? 'জমা নিলাম' : 'আমি দিলাম'} ${formatTaka(s.amountPoisha)}'),
                      subtitle: Text(
                          '${formatDate(s.date)}${s.note.isEmpty ? '' : ' · ${s.note}'}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () async {
                          final ok = await confirmDialog(
                              context, 'মুছবেন?', 'এই রেকর্ড মুছে যাবে।');
                          if (!ok) return;
                          await AppDatabase.instance
                              .deleteSettlement(s.id!);
                          await _load();
                          widget.onChanged?.call();
                        },
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                Text('অর্ডার', style: Theme.of(context).textTheme.titleMedium),
                if (_orders.isEmpty) const Text('কোনো অর্ডার নেই'),
                for (final o in _orders)
                  Card(
                    child: ListTile(
                      title: Text(o.place),
                      subtitle: Text(
                          'কালেকশন ${formatTaka(o.collectionPoisha)} · লাভ ${formatTaka(o.profitPoisha)} · ${formatDate(o.date)}'),
                    ),
                  ),
              ],
            ),
    );
  }
}

class MenSettingsScreen extends StatefulWidget {
  const MenSettingsScreen({super.key});

  @override
  State<MenSettingsScreen> createState() => _MenSettingsScreenState();
}

class _MenSettingsScreenState extends State<MenSettingsScreen> {
  List<DeliveryMan> _men = [];
  Map<String, int> _places = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = AppDatabase.instance;
    final men = await db.deliveryMen();
    final places = await db.placeCharges();
    if (mounted) {
      setState(() {
        _men = men;
        _places = places;
        _loading = false;
      });
    }
  }

  Future<void> _addMan() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('নতুন ডেলিভারি ম্যান'),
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
    await AppDatabase.instance.saveMan(
        DeliveryMan(name: name, colorIndex: _men.length % tagColors.length));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ডেলিভারি সেটিংস')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('ডেলিভারি ম্যান',
                        style: Theme.of(context).textTheme.titleMedium),
                    IconButton(
                        icon: const Icon(Icons.person_add),
                        onPressed: _addMan),
                  ],
                ),
                if (_men.isEmpty) const Text('কোনো ম্যান নেই'),
                for (final man in _men)
                  Card(
                    child: ListTile(
                      title: Row(children: [
                        NameTag(name: man.name, colorIndex: man.colorIndex),
                      ]),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () async {
                          final deleted = await AppDatabase.instance
                              .deleteMan(man.id!);
                          if (!deleted && mounted) {
                            showSnack(context,
                                'যার অর্ডার/জমা আছে তাকে মোছা যাবে না; নাম বদলে ব্যবহার করুন');
                          }
                          await _load();
                        },
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                Text('জায়গা ও চার্জ (অর্ডার থেকে নিজে শেখে)',
                    style: Theme.of(context).textTheme.titleMedium),
                if (_places.isEmpty) const Text('কোনো জায়গা সংরক্ষিত নেই'),
                for (final e in _places.entries)
                  Card(
                    child: ListTile(
                      title: Text(e.key),
                      trailing: Text(formatTaka(e.value)),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _PayRow {
  _PayRow({String restaurant = '', int amountPoisha = 0, this.paidByMan = false})
      : restaurant = TextEditingController(text: restaurant),
        amount = TextEditingController(
            text: amountPoisha == 0 ? '' : '${amountPoisha / 100}');
  final TextEditingController restaurant;
  final TextEditingController amount;
  bool paidByMan;
}

class OrderFormScreen extends StatefulWidget {
  const OrderFormScreen({super.key, required this.men, this.order});
  final List<DeliveryMan> men;
  final DeliveryOrder? order;

  @override
  State<OrderFormScreen> createState() => _OrderFormScreenState();
}

class _OrderFormScreenState extends State<OrderFormScreen> {
  late int _manId;
  late DateTime _date;
  late final TextEditingController _place;
  late final TextEditingController _collection;
  late final TextEditingController _charge;
  late final TextEditingController _note;
  final List<_PayRow> _pays = [];
  Map<String, int> _placeCharges = {};
  List<String> _restaurants = [];

  @override
  void initState() {
    super.initState();
    final o = widget.order;
    _manId = o?.manId ?? widget.men.first.id!;
    _date = o?.date ?? DateTime.now();
    _place = TextEditingController(text: o?.place ?? '');
    _collection = TextEditingController(
        text: o == null ? '' : '${o.collectionPoisha / 100}');
    _charge =
        TextEditingController(text: o == null ? '' : '${o.chargePoisha / 100}');
    _note = TextEditingController(text: o?.note ?? '');
    if (o != null && o.pays.isNotEmpty) {
      for (final p in o.pays) {
        _pays.add(_PayRow(
            restaurant: p.restaurant,
            amountPoisha: p.amountPoisha,
            paidByMan: p.paidByMan));
      }
    } else {
      _pays.add(_PayRow());
    }
    _loadSuggestions();
  }

  Future<void> _loadSuggestions() async {
    final db = AppDatabase.instance;
    final places = await db.placeCharges();
    final restaurants = await db.distinctRestaurants();
    if (mounted) {
      setState(() {
        _placeCharges = places;
        _restaurants = restaurants;
      });
    }
  }

  @override
  void dispose() {
    _place.dispose();
    _collection.dispose();
    _charge.dispose();
    _note.dispose();
    for (final row in _pays) {
      row.restaurant.dispose();
      row.amount.dispose();
    }
    super.dispose();
  }

  int get _payTotal => _pays.fold(
      0, (s, r) => s + (parseTaka(r.amount.text) ?? 0));
  int get _profit =>
      (parseTaka(_collection.text) ?? 0) -
      _payTotal -
      (parseTaka(_charge.text) ?? 0);

  Future<void> _save() async {
    final collection = parseTaka(_collection.text);
    if (collection == null) {
      showSnack(context, 'কালেকশনের টাকা দিন');
      return;
    }
    final pays = <RestaurantPay>[];
    for (final row in _pays) {
      final amount = parseTaka(row.amount.text);
      if (row.restaurant.text.trim().isEmpty && (amount == null || amount == 0)) {
        continue;
      }
      if (row.restaurant.text.trim().isEmpty || amount == null) {
        showSnack(context, 'প্রতিটি রেস্টুরেন্টের নাম ও টাকা দিন');
        return;
      }
      pays.add(RestaurantPay(
        restaurant: row.restaurant.text.trim(),
        amountPoisha: amount,
        paidByMan: row.paidByMan,
      ));
    }
    await AppDatabase.instance.saveOrder(DeliveryOrder(
      id: widget.order?.id,
      manId: _manId,
      date: _date,
      place: _place.text.trim(),
      collectionPoisha: collection,
      chargePoisha: parseTaka(_charge.text) ?? 0,
      note: _note.text.trim(),
      pays: pays,
    ));
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    if (widget.order?.id == null) return;
    final ok = await confirmDialog(context, 'অর্ডার মুছবেন?', 'অর্ডারটি মুছে যাবে।');
    if (!ok) return;
    await AppDatabase.instance.deleteOrder(widget.order!.id!);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.order == null ? 'অর্ডার যোগ করুন' : 'অর্ডার সম্পাদনা'),
        actions: [
          if (widget.order != null)
            IconButton(icon: const Icon(Icons.delete), onPressed: _delete),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('ডেলিভারি ম্যান'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final man in widget.men)
                ChoiceChip(
                  label: Text(man.name),
                  selected: _manId == man.id,
                  selectedColor:
                      tagColor(man.colorIndex).withValues(alpha: 0.3),
                  onSelected: (_) => setState(() => _manId = man.id!),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: Text('তারিখ: ${formatDate(_date)}')),
              TextButton(
                onPressed: () async {
                  final picked = await pickDate(context, _date);
                  if (picked != null) setState(() => _date = picked);
                },
                child: const Text('তারিখ বাছুন'),
              ),
            ],
          ),
          Autocomplete<String>(
            initialValue: TextEditingValue(text: _place.text),
            optionsBuilder: (value) => _placeCharges.keys.where(
                (o) => o.toLowerCase().contains(value.text.toLowerCase())),
            onSelected: (v) {
              _place.text = v;
              final charge = _placeCharges[v];
              if (charge != null) {
                setState(() => _charge.text = '${charge / 100}');
              }
            },
            fieldViewBuilder: (context, controller, focusNode, onSubmit) {
              controller.text = _place.text;
              controller.selection =
                  TextSelection.collapsed(offset: controller.text.length);
              return TextField(
                controller: controller,
                focusNode: focusNode,
                decoration: const InputDecoration(labelText: 'জায়গা'),
                onChanged: (v) => _place.text = v,
              );
            },
          ),
          if (_placeCharges.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final e in _placeCharges.entries.take(6))
                  ActionChip(
                    label: Text(e.key),
                    onPressed: () => setState(() {
                      _place.text = e.key;
                      _charge.text = '${e.value / 100}';
                    }),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _collection,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
                labelText: 'কাস্টমার থেকে কালেকশন', prefixText: '৳ '),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _charge,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
                labelText: 'ডেলিভারি চার্জ', prefixText: '৳ '),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('রেস্টুরেন্ট পে',
                  style: Theme.of(context).textTheme.titleMedium),
              IconButton(
                icon: const Icon(Icons.add_circle),
                tooltip: 'রেস্টুরেন্ট যোগ করুন',
                onPressed: () => setState(() => _pays.add(_PayRow())),
              ),
            ],
          ),
          for (var i = 0; i < _pays.length; i++)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Autocomplete<String>(
                      initialValue:
                          TextEditingValue(text: _pays[i].restaurant.text),
                      optionsBuilder: (value) => _restaurants.where((o) =>
                          o.toLowerCase().contains(value.text.toLowerCase())),
                      onSelected: (v) => _pays[i].restaurant.text = v,
                      fieldViewBuilder:
                          (context, controller, focusNode, onSubmit) {
                        controller.text = _pays[i].restaurant.text;
                        controller.selection = TextSelection.collapsed(
                            offset: controller.text.length);
                        return TextField(
                          controller: controller,
                          focusNode: focusNode,
                          decoration:
                              const InputDecoration(labelText: 'রেস্টুরেন্ট'),
                          onChanged: (v) => _pays[i].restaurant.text = v,
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _pays[i].amount,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: const InputDecoration(
                                labelText: 'পে-র টাকা', prefixText: '৳ '),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SegmentedButton<bool>(
                          segments: const [
                            ButtonSegment(value: false, label: Text('আমি')),
                            ButtonSegment(value: true, label: Text('ম্যান')),
                          ],
                          selected: {_pays[i].paidByMan},
                          onSelectionChanged: (s) =>
                              setState(() => _pays[i].paidByMan = s.first),
                        ),
                        if (_pays.length > 1)
                          IconButton(
                            icon: const Icon(Icons.remove_circle),
                            onPressed: () =>
                                setState(() => _pays.removeAt(i)),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            decoration: const InputDecoration(labelText: 'নোট (ঐচ্ছিক)'),
          ),
          const SizedBox(height: 16),
          Card(
            color: AppColors.accent.withValues(alpha: 0.15),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'রেস্টুরেন্ট মোট ${formatTaka(_payTotal)} · লাভ ${formatTaka(_profit, sign: true)}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _save, child: const Text('সেভ করুন')),
        ],
      ),
    );
  }
}
