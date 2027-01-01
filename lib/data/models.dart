/// ডেটা মডেল। টাকা সবসময় পয়সায় int।
library;

enum TxType { income, expense, transfer, loan }

extension TxTypeBn on TxType {
  String get label => switch (this) {
        TxType.income => 'আয়',
        TxType.expense => 'ব্যয়',
        TxType.transfer => 'ট্রান্সফার',
        TxType.loan => 'ঋণ',
      };

  /// নিট/লাভের হিসাবে ধরা হয় কিনা (ট্রান্সফার ও ঋণ বাদ)।
  bool get countsInNet => this == TxType.income || this == TxType.expense;
}

/// দুই স্তরের লেনদেন: টাইটেল (ব্যক্তি/হিসাব) × খাত।
class Tx {
  const Tx({
    this.id,
    required this.type,
    required this.title,
    required this.category,
    required this.amountPoisha,
    this.date,
    this.note = '',
    this.excludeFromBazar = false,
  });

  final int? id;
  final TxType type;
  final String title;
  final String category;
  final int amountPoisha;
  final DateTime? date; // null = তারিখ নেই
  final String note;
  final bool excludeFromBazar;

  int get signedPoisha =>
      type == TxType.income ? amountPoisha : -amountPoisha;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'type': type.name,
        'title': title,
        'category': category,
        'amount_poisha': amountPoisha,
        'date_ms': date?.millisecondsSinceEpoch,
        'note': note,
        'exclude_bazar': excludeFromBazar ? 1 : 0,
        'created_ms': DateTime.now().millisecondsSinceEpoch,
      };

  factory Tx.fromMap(Map<String, Object?> m) => Tx(
        id: m['id'] as int?,
        type: TxType.values.firstWhere(
          (t) => t.name == m['type'],
          orElse: () => TxType.expense,
        ),
        title: (m['title'] as String?) ?? '',
        category: (m['category'] as String?) ?? '',
        amountPoisha: (m['amount_poisha'] as num?)?.toInt() ?? 0,
        date: m['date_ms'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch((m['date_ms'] as num).toInt()),
        note: (m['note'] as String?) ?? '',
        excludeFromBazar: (m['exclude_bazar'] as num?)?.toInt() == 1,
      );
}

class Person {
  const Person({this.id, required this.name, this.colorIndex = 0, this.phone = ''});
  final int? id;
  final String name;
  final int colorIndex;
  final String phone;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'color_index': colorIndex,
        'phone': phone,
      };

  factory Person.fromMap(Map<String, Object?> m) => Person(
        id: m['id'] as int?,
        name: (m['name'] as String?) ?? '',
        colorIndex: (m['color_index'] as num?)?.toInt() ?? 0,
        phone: (m['phone'] as String?) ?? '',
      );
}

/// বাকি: receivable = আমি পাব, payable = আমি দেব।
class Baki {
  const Baki({
    this.id,
    required this.personId,
    required this.receivable,
    required this.amountPoisha,
    required this.date,
    this.note = '',
    this.paidPoisha = 0,
  });

  final int? id;
  final int personId;
  final bool receivable;
  final int amountPoisha;
  final DateTime date;
  final String note;
  final int paidPoisha; // আংশিক শোধের মোট (যোগ করে আনা হয়)

  int get remainingPoisha => amountPoisha - paidPoisha;
  bool get settled => remainingPoisha <= 0;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'person_id': personId,
        'receivable': receivable ? 1 : 0,
        'amount_poisha': amountPoisha,
        'date_ms': date.millisecondsSinceEpoch,
        'note': note,
      };
}

class BakiPayment {
  const BakiPayment({
    this.id,
    required this.bakiId,
    required this.amountPoisha,
    required this.date,
    this.note = '',
  });
  final int? id;
  final int bakiId;
  final int amountPoisha;
  final DateTime date;
  final String note;
}

enum CycleType { weekly, monthly }

/// ভাড়া/কিস্তি/বিলের জমা খাত।
class SavingsGoal {
  const SavingsGoal({
    this.id,
    required this.name,
    required this.totalPoisha,
    required this.cycle,
    required this.startValue, // সাপ্তাহিক: বার 1-7 (সোম=1), মাসিক: তারিখ 1-28
    this.active = true,
  });

  final int? id;
  final String name;
  final int totalPoisha;
  final CycleType cycle;
  final int startValue;
  final bool active;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'total_poisha': totalPoisha,
        'cycle': cycle.name,
        'start_value': startValue,
        'active': active ? 1 : 0,
      };

  factory SavingsGoal.fromMap(Map<String, Object?> m) => SavingsGoal(
        id: m['id'] as int?,
        name: (m['name'] as String?) ?? '',
        totalPoisha: (m['total_poisha'] as num?)?.toInt() ?? 0,
        cycle: m['cycle'] == 'weekly' ? CycleType.weekly : CycleType.monthly,
        startValue: (m['start_value'] as num?)?.toInt() ?? 1,
        active: (m['active'] as num?)?.toInt() != 0,
      );
}

class Bill {
  const Bill({
    this.id,
    required this.name,
    required this.amountPoisha,
    required this.dueDate,
    this.repeatsMonthly = true,
    this.paid = false,
  });
  final int? id;
  final String name;
  final int amountPoisha;
  final DateTime dueDate;
  final bool repeatsMonthly;
  final bool paid;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'amount_poisha': amountPoisha,
        'due_ms': dueDate.millisecondsSinceEpoch,
        'repeats_monthly': repeatsMonthly ? 1 : 0,
        'paid': paid ? 1 : 0,
      };

  factory Bill.fromMap(Map<String, Object?> m) => Bill(
        id: m['id'] as int?,
        name: (m['name'] as String?) ?? '',
        amountPoisha: (m['amount_poisha'] as num?)?.toInt() ?? 0,
        dueDate:
            DateTime.fromMillisecondsSinceEpoch((m['due_ms'] as num).toInt()),
        repeatsMonthly: (m['repeats_monthly'] as num?)?.toInt() == 1,
        paid: (m['paid'] as num?)?.toInt() == 1,
      );
}

class DeliveryMan {
  const DeliveryMan({this.id, required this.name, this.colorIndex = 0});
  final int? id;
  final String name;
  final int colorIndex;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'color_index': colorIndex,
      };

  factory DeliveryMan.fromMap(Map<String, Object?> m) => DeliveryMan(
        id: m['id'] as int?,
        name: (m['name'] as String?) ?? '',
        colorIndex: (m['color_index'] as num?)?.toInt() ?? 0,
      );
}

class RestaurantPay {
  const RestaurantPay({
    this.id,
    this.orderId,
    required this.restaurant,
    required this.amountPoisha,
    required this.paidByMan, // true = ম্যান দিয়েছে, false = আমি দিয়েছি
  });
  final int? id;
  final int? orderId;
  final String restaurant;
  final int amountPoisha;
  final bool paidByMan;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'order_id': orderId,
        'restaurant': restaurant,
        'amount_poisha': amountPoisha,
        'paid_by_man': paidByMan ? 1 : 0,
      };

  factory RestaurantPay.fromMap(Map<String, Object?> m) => RestaurantPay(
        id: m['id'] as int?,
        orderId: m['order_id'] as int?,
        restaurant: (m['restaurant'] as String?) ?? '',
        amountPoisha: (m['amount_poisha'] as num?)?.toInt() ?? 0,
        paidByMan: (m['paid_by_man'] as num?)?.toInt() == 1,
      );
}

class DeliveryOrder {
  const DeliveryOrder({
    this.id,
    required this.manId,
    required this.date,
    required this.place,
    required this.collectionPoisha,
    required this.chargePoisha,
    this.note = '',
    this.pays = const [],
  });

  final int? id;
  final int manId;
  final DateTime date;
  final String place;
  final int collectionPoisha;
  final int chargePoisha;
  final String note;
  final List<RestaurantPay> pays;

  int get restaurantTotalPoisha =>
      pays.fold(0, (sum, p) => sum + p.amountPoisha);
  int get manPaidPoisha => pays
      .where((p) => p.paidByMan)
      .fold(0, (sum, p) => sum + p.amountPoisha);

  /// লাভ = কালেকশন − রেস্টুরেন্ট পে − চার্জ।
  int get profitPoisha =>
      collectionPoisha - restaurantTotalPoisha - chargePoisha;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'man_id': manId,
        'date_ms': date.millisecondsSinceEpoch,
        'place': place,
        'collection_poisha': collectionPoisha,
        'charge_poisha': chargePoisha,
        'note': note,
        'created_ms': DateTime.now().millisecondsSinceEpoch,
      };

  factory DeliveryOrder.fromMap(
    Map<String, Object?> m, {
    List<RestaurantPay> pays = const [],
  }) =>
      DeliveryOrder(
        id: m['id'] as int?,
        manId: (m['man_id'] as num?)?.toInt() ?? 0,
        date: DateTime.fromMillisecondsSinceEpoch((m['date_ms'] as num).toInt()),
        place: (m['place'] as String?) ?? '',
        collectionPoisha: (m['collection_poisha'] as num?)?.toInt() ?? 0,
        chargePoisha: (m['charge_poisha'] as num?)?.toInt() ?? 0,
        note: (m['note'] as String?) ?? '',
        pays: pays,
      );
}

/// ম্যানের জমা/পেমেন্ট: deposit = ম্যান জমা দিয়েছে, payout = আমি দিয়েছি।
class Settlement {
  const Settlement({
    this.id,
    required this.manId,
    required this.isDeposit,
    required this.amountPoisha,
    required this.date,
    this.note = '',
  });
  final int? id;
  final int manId;
  final bool isDeposit;
  final int amountPoisha;
  final DateTime date;
  final String note;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'man_id': manId,
        'is_deposit': isDeposit ? 1 : 0,
        'amount_poisha': amountPoisha,
        'date_ms': date.millisecondsSinceEpoch,
        'note': note,
      };

  factory Settlement.fromMap(Map<String, Object?> m) => Settlement(
        id: m['id'] as int?,
        manId: (m['man_id'] as num?)?.toInt() ?? 0,
        isDeposit: (m['is_deposit'] as num?)?.toInt() == 1,
        amountPoisha: (m['amount_poisha'] as num?)?.toInt() ?? 0,
        date: DateTime.fromMillisecondsSinceEpoch((m['date_ms'] as num).toInt()),
        note: (m['note'] as String?) ?? '',
      );
}
