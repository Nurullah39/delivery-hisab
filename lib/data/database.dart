import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../core/app_config.dart';
import 'models.dart';

/// SQLite ডেটাবেস — অফলাইন-প্রথম, সব তথ্য ফোনেই থাকে।
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  static const backupTables = [
    'transactions',
    'persons',
    'baki',
    'baki_payments',
    'savings_goals',
    'savings_deposits',
    'bills',
    'delivery_men',
    'delivery_orders',
    'restaurant_pays',
    'settlements',
    'place_charges',
    'settings',
  ];

  Future<Database> get db async {
    _db ??= await openDatabase(
      p.join(await getDatabasesPath(), AppConfig.databaseName),
      version: 1,
      onCreate: (db, version) async {
        final batch = db.batch();
        batch.execute('''
          CREATE TABLE transactions(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            type TEXT NOT NULL,
            title TEXT NOT NULL,
            category TEXT NOT NULL,
            amount_poisha INTEGER NOT NULL,
            date_ms INTEGER,
            note TEXT NOT NULL DEFAULT '',
            exclude_bazar INTEGER NOT NULL DEFAULT 0,
            created_ms INTEGER NOT NULL DEFAULT 0
          )''');
        batch.execute('''
          CREATE TABLE persons(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            color_index INTEGER NOT NULL DEFAULT 0,
            phone TEXT NOT NULL DEFAULT ''
          )''');
        batch.execute('''
          CREATE TABLE baki(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            person_id INTEGER NOT NULL,
            receivable INTEGER NOT NULL,
            amount_poisha INTEGER NOT NULL,
            date_ms INTEGER NOT NULL,
            note TEXT NOT NULL DEFAULT ''
          )''');
        batch.execute('''
          CREATE TABLE baki_payments(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            baki_id INTEGER NOT NULL,
            amount_poisha INTEGER NOT NULL,
            date_ms INTEGER NOT NULL,
            note TEXT NOT NULL DEFAULT ''
          )''');
        batch.execute('''
          CREATE TABLE savings_goals(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            total_poisha INTEGER NOT NULL,
            cycle TEXT NOT NULL,
            start_value INTEGER NOT NULL,
            active INTEGER NOT NULL DEFAULT 1
          )''');
        batch.execute('''
          CREATE TABLE savings_deposits(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            goal_id INTEGER NOT NULL,
            amount_poisha INTEGER NOT NULL,
            date_ms INTEGER NOT NULL,
            tx_id INTEGER
          )''');
        batch.execute('''
          CREATE TABLE bills(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            amount_poisha INTEGER NOT NULL,
            due_ms INTEGER NOT NULL,
            repeats_monthly INTEGER NOT NULL DEFAULT 1,
            paid INTEGER NOT NULL DEFAULT 0
          )''');
        batch.execute('''
          CREATE TABLE delivery_men(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            color_index INTEGER NOT NULL DEFAULT 0
          )''');
        batch.execute('''
          CREATE TABLE delivery_orders(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            man_id INTEGER NOT NULL,
            date_ms INTEGER NOT NULL,
            place TEXT NOT NULL DEFAULT '',
            collection_poisha INTEGER NOT NULL,
            charge_poisha INTEGER NOT NULL DEFAULT 0,
            note TEXT NOT NULL DEFAULT '',
            created_ms INTEGER NOT NULL DEFAULT 0
          )''');
        batch.execute('''
          CREATE TABLE restaurant_pays(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            order_id INTEGER NOT NULL,
            restaurant TEXT NOT NULL,
            amount_poisha INTEGER NOT NULL,
            paid_by_man INTEGER NOT NULL DEFAULT 0
          )''');
        batch.execute('''
          CREATE TABLE settlements(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            man_id INTEGER NOT NULL,
            is_deposit INTEGER NOT NULL,
            amount_poisha INTEGER NOT NULL,
            date_ms INTEGER NOT NULL,
            note TEXT NOT NULL DEFAULT ''
          )''');
        batch.execute('''
          CREATE TABLE place_charges(
            place TEXT PRIMARY KEY,
            charge_poisha INTEGER NOT NULL
          )''');
        batch.execute('''
          CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT NOT NULL)''');
        await batch.commit(noResult: true);
      },
    );
    return _db!;
  }

  // ---- সেটিংস --------------------------------------------------------
  Future<String?> setting(String key) async {
    final rows = await (await db)
        .query('settings', where: 'key = ?', whereArgs: [key], limit: 1);
    return rows.isEmpty ? null : rows.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    await (await db).insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // ---- লেনদেন --------------------------------------------------------
  Future<int> saveTx(Tx tx) async {
    final d = await db;
    if (tx.id == null) return d.insert('transactions', tx.toMap());
    await d.update('transactions', tx.toMap(),
        where: 'id = ?', whereArgs: [tx.id]);
    return tx.id!;
  }

  Future<void> deleteTx(int id) async =>
      (await db).delete('transactions', where: 'id = ?', whereArgs: [id]);

  Future<List<Tx>> allTx() async {
    final rows = await (await db).query('transactions',
        orderBy: 'date_ms IS NULL, date_ms DESC, id DESC');
    return rows.map(Tx.fromMap).toList();
  }

  Future<List<String>> distinctTitles() async => _distinct('title');
  Future<List<String>> distinctCategories() async => _distinct('category');

  Future<List<String>> _distinct(String column) async {
    final rows = await (await db).rawQuery(
        'SELECT $column AS v, COUNT(*) c FROM transactions '
        'GROUP BY $column ORDER BY c DESC');
    return rows.map((r) => r['v'] as String).toList();
  }

  /// এই মাসে দিন অনুযায়ী বাজার খরচ (খাত 'বাজার', বাদ-পতাকা ছাড়া)।
  Future<Map<DateTime, int>> bazarSpentByDay(DateTime month) async {
    final start = DateTime(month.year, month.month, 1);
    final end = DateTime(month.year, month.month + 1, 1);
    final rows = await (await db).query(
      'transactions',
      where: "type = 'expense' AND category = 'বাজার' AND exclude_bazar = 0 "
          'AND date_ms >= ? AND date_ms < ?',
      whereArgs: [start.millisecondsSinceEpoch, end.millisecondsSinceEpoch],
    );
    final map = <DateTime, int>{};
    for (final tx in rows.map(Tx.fromMap)) {
      final day = DateTime(tx.date!.year, tx.date!.month, tx.date!.day);
      map[day] = (map[day] ?? 0) + tx.amountPoisha;
    }
    return map;
  }

  // ---- ব্যক্তি ও বাকি -------------------------------------------------
  Future<List<Person>> persons() async {
    final rows = await (await db).query('persons', orderBy: 'name');
    return rows.map(Person.fromMap).toList();
  }

  Future<int> savePerson(Person person) async {
    final d = await db;
    if (person.id == null) return d.insert('persons', person.toMap());
    await d.update('persons', person.toMap(),
        where: 'id = ?', whereArgs: [person.id]);
    return person.id!;
  }

  Future<List<Baki>> bakiList({int? personId}) async {
    final rows = await (await db).rawQuery(
      'SELECT b.*, COALESCE(SUM(p.amount_poisha),0) AS paid '
      'FROM baki b LEFT JOIN baki_payments p ON p.baki_id = b.id '
      '${personId == null ? '' : 'WHERE b.person_id = ? '}'
      'GROUP BY b.id ORDER BY b.date_ms DESC',
      personId == null ? null : [personId],
    );
    return rows
        .map((m) => Baki(
              id: m['id'] as int?,
              personId: (m['person_id'] as num).toInt(),
              receivable: (m['receivable'] as num).toInt() == 1,
              amountPoisha: (m['amount_poisha'] as num).toInt(),
              date: DateTime.fromMillisecondsSinceEpoch(
                  (m['date_ms'] as num).toInt()),
              note: (m['note'] as String?) ?? '',
              paidPoisha: (m['paid'] as num).toInt(),
            ))
        .toList();
  }

  Future<int> addBaki(Baki baki) async =>
      (await db).insert('baki', baki.toMap());

  Future<void> deleteBaki(int id) async {
    final d = await db;
    await d.delete('baki_payments', where: 'baki_id = ?', whereArgs: [id]);
    await d.delete('baki', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> addBakiPayment(BakiPayment payment) async {
    await (await db).insert('baki_payments', {
      'baki_id': payment.bakiId,
      'amount_poisha': payment.amountPoisha,
      'date_ms': payment.date.millisecondsSinceEpoch,
      'note': payment.note,
    });
  }

  Future<List<BakiPayment>> bakiPayments(int bakiId) async {
    final rows = await (await db).query('baki_payments',
        where: 'baki_id = ?', whereArgs: [bakiId], orderBy: 'date_ms DESC');
    return rows
        .map((m) => BakiPayment(
              id: m['id'] as int?,
              bakiId: (m['baki_id'] as num).toInt(),
              amountPoisha: (m['amount_poisha'] as num).toInt(),
              date: DateTime.fromMillisecondsSinceEpoch(
                  (m['date_ms'] as num).toInt()),
              note: (m['note'] as String?) ?? '',
            ))
        .toList();
  }

  // ---- জমা খাত -------------------------------------------------------
  Future<List<SavingsGoal>> savingsGoals() async {
    final rows = await (await db)
        .query('savings_goals', where: 'active = 1', orderBy: 'id');
    return rows.map(SavingsGoal.fromMap).toList();
  }

  Future<int> saveGoal(SavingsGoal goal) async {
    final d = await db;
    if (goal.id == null) return d.insert('savings_goals', goal.toMap());
    await d.update('savings_goals', goal.toMap(),
        where: 'id = ?', whereArgs: [goal.id]);
    return goal.id!;
  }

  Future<void> deleteGoal(int id) async {
    final d = await db;
    await d.delete('savings_deposits', where: 'goal_id = ?', whereArgs: [id]);
    await d.delete('savings_goals', where: 'id = ?', whereArgs: [id]);
  }

  /// জমা যোগ: জমার রেকর্ড + ব্যয় লেনদেন (টাইটেল = খাতের নাম, খাত = 'দৈনিক জমা')।
  Future<void> addDeposit(SavingsGoal goal, int amountPoisha, DateTime date) async {
    final d = await db;
    await d.transaction((txn) async {
      final txId = await txn.insert(
        'transactions',
        Tx(
          type: TxType.expense,
          title: goal.name,
          category: 'দৈনিক জমা',
          amountPoisha: amountPoisha,
          date: date,
        ).toMap(),
      );
      await txn.insert('savings_deposits', {
        'goal_id': goal.id,
        'amount_poisha': amountPoisha,
        'date_ms': date.millisecondsSinceEpoch,
        'tx_id': txId,
      });
    });
  }

  /// চক্রের মধ্যে জমা: আজকের আগে ও আজকের আলাদা করে।
  Future<({int beforeToday, int today})> depositsInCycle(
    int goalId,
    DateTime cycleStart,
    DateTime cycleEndExclusive,
    DateTime today,
  ) async {
    final rows = await (await db).query(
      'savings_deposits',
      where: 'goal_id = ? AND date_ms >= ? AND date_ms < ?',
      whereArgs: [
        goalId,
        cycleStart.millisecondsSinceEpoch,
        cycleEndExclusive.millisecondsSinceEpoch,
      ],
    );
    var before = 0;
    var todaySum = 0;
    final todayStart = DateTime(today.year, today.month, today.day);
    for (final r in rows) {
      final ms = (r['date_ms'] as num).toInt();
      final amount = (r['amount_poisha'] as num).toInt();
      if (ms >= todayStart.millisecondsSinceEpoch) {
        todaySum += amount;
      } else {
        before += amount;
      }
    }
    return (beforeToday: before, today: todaySum);
  }

  // ---- বিল -----------------------------------------------------------
  Future<List<Bill>> bills() async {
    final rows = await (await db).query('bills', orderBy: 'due_ms');
    return rows.map(Bill.fromMap).toList();
  }

  Future<int> saveBill(Bill bill) async {
    final d = await db;
    if (bill.id == null) return d.insert('bills', bill.toMap());
    await d.update('bills', bill.toMap(), where: 'id = ?', whereArgs: [bill.id]);
    return bill.id!;
  }

  Future<void> deleteBill(int id) async =>
      (await db).delete('bills', where: 'id = ?', whereArgs: [id]);

  // ---- ডেলিভারি ------------------------------------------------------
  Future<List<DeliveryMan>> deliveryMen() async {
    final rows = await (await db).query('delivery_men', orderBy: 'id');
    return rows.map(DeliveryMan.fromMap).toList();
  }

  Future<int> saveMan(DeliveryMan man) async {
    final d = await db;
    if (man.id == null) return d.insert('delivery_men', man.toMap());
    await d.update('delivery_men', man.toMap(),
        where: 'id = ?', whereArgs: [man.id]);
    return man.id!;
  }

  /// যার অর্ডার/জমা আছে তাকে মোছা যাবে না; মোছা গেলে true।
  Future<bool> deleteMan(int id) async {
    final d = await db;
    final orders = Sqflite.firstIntValue(await d.rawQuery(
            'SELECT COUNT(*) FROM delivery_orders WHERE man_id = ?', [id])) ??
        0;
    final settlements = Sqflite.firstIntValue(await d.rawQuery(
            'SELECT COUNT(*) FROM settlements WHERE man_id = ?', [id])) ??
        0;
    if (orders > 0 || settlements > 0) return false;
    await d.delete('delivery_men', where: 'id = ?', whereArgs: [id]);
    return true;
  }

  Future<List<DeliveryOrder>> orders({int? manId}) async {
    final d = await db;
    final rows = await d.query(
      'delivery_orders',
      where: manId == null ? null : 'man_id = ?',
      whereArgs: manId == null ? null : [manId],
      orderBy: 'date_ms DESC, id DESC',
    );
    final payRows = await d.query('restaurant_pays');
    final paysByOrder = <int, List<RestaurantPay>>{};
    for (final m in payRows) {
      final pay = RestaurantPay.fromMap(m);
      paysByOrder.putIfAbsent(pay.orderId!, () => []).add(pay);
    }
    return rows
        .map((m) => DeliveryOrder.fromMap(m,
            pays: paysByOrder[m['id'] as int] ?? const []))
        .toList();
  }

  Future<int> saveOrder(DeliveryOrder order) async {
    final d = await db;
    late int orderId;
    await d.transaction((txn) async {
      if (order.id == null) {
        orderId = await txn.insert('delivery_orders', order.toMap());
      } else {
        orderId = order.id!;
        await txn.update('delivery_orders', order.toMap(),
            where: 'id = ?', whereArgs: [orderId]);
        await txn.delete('restaurant_pays',
            where: 'order_id = ?', whereArgs: [orderId]);
      }
      for (final pay in order.pays) {
        await txn.insert('restaurant_pays', {
          'order_id': orderId,
          'restaurant': pay.restaurant,
          'amount_poisha': pay.amountPoisha,
          'paid_by_man': pay.paidByMan ? 1 : 0,
        });
      }
    });
    // জায়গা-চার্জ নিজে শেখে।
    if (order.place.trim().isNotEmpty) {
      await d.insert(
        'place_charges',
        {'place': order.place.trim(), 'charge_poisha': order.chargePoisha},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    return orderId;
  }

  Future<void> deleteOrder(int id) async {
    final d = await db;
    await d.delete('restaurant_pays', where: 'order_id = ?', whereArgs: [id]);
    await d.delete('delivery_orders', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Settlement>> settlements({int? manId}) async {
    final rows = await (await db).query(
      'settlements',
      where: manId == null ? null : 'man_id = ?',
      whereArgs: manId == null ? null : [manId],
      orderBy: 'date_ms DESC, id DESC',
    );
    return rows.map(Settlement.fromMap).toList();
  }

  Future<int> addSettlement(Settlement s) async =>
      (await db).insert('settlements', s.toMap());

  Future<void> deleteSettlement(int id) async =>
      (await db).delete('settlements', where: 'id = ?', whereArgs: [id]);

  Future<Map<String, int>> placeCharges() async {
    final rows = await (await db).query('place_charges', orderBy: 'place');
    return {
      for (final r in rows)
        r['place'] as String: (r['charge_poisha'] as num).toInt(),
    };
  }

  Future<List<String>> distinctRestaurants() async {
    final rows = await (await db).rawQuery(
        'SELECT restaurant AS v, COUNT(*) c FROM restaurant_pays '
        'GROUP BY restaurant ORDER BY c DESC');
    return rows.map((r) => r['v'] as String).toList();
  }

  // ---- ব্যাকআপ -------------------------------------------------------
  Future<Map<String, List<Map<String, Object?>>>> exportAllTables() async {
    final d = await db;
    return {for (final t in backupTables) t: await d.query(t)};
  }

  /// সতর্কতা: বর্তমান সব তথ্য মুছে ব্যাকআপের তথ্য বসবে।
  Future<void> importAllTables(
      Map<String, List<Map<String, Object?>>> data) async {
    final d = await db;
    await d.transaction((txn) async {
      for (final table in backupTables) {
        await txn.delete(table);
        for (final row in data[table] ?? const []) {
          await txn.insert(table, row,
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    });
  }
}
