import 'package:flutter_test/flutter_test.dart';
import 'package:delivery_hisab/core/bangla.dart';
import 'package:delivery_hisab/data/logic.dart';
import 'package:delivery_hisab/data/models.dart';

void main() {
  group('বাংলা অঙ্ক ও টাকা', () {
    test('formatTaka বাংলা অঙ্কে', () {
      expect(formatTaka(125000), '৳১,২৫০');
      expect(formatTaka(-50000), '-৳৫০০');
      expect(formatTaka(123456789), '৳১২,৩৪,৫৬৭.৮৯');
    });

    test('parseTaka বাংলা ও ইংরেজি অঙ্ক', () {
      expect(parseTaka('১,২৫০'), 125000);
      expect(parseTaka('1250.50'), 125050);
      expect(parseTaka('abc'), isNull);
    });
  });

  group('বাজার বাজেট ক্যারি-ওভার', () {
    test('কম খরচে পরের দিন বাজেট বাড়ে, বেশি খরচে কমে', () {
      final days = bazarBudgetDays(
        dailyAllocationPoisha: 40000,
        spentByDay: {
          DateTime(2027, 1, 1): 30000, // ১০০ বাকি
          DateTime(2027, 1, 2): 60000, // বাজেট ৫০০, খরচ ৬০০
        },
        today: DateTime(2027, 1, 3),
      );
      expect(days.length, 3);
      expect(days[0].budgetPoisha, 40000);
      expect(days[1].budgetPoisha, 50000);
      expect(days[2].budgetPoisha, 30000);
    });
  });

  group('দৈনিক জমা লক্ষ্য', () {
    test('catch-up: পিছিয়ে পড়লে লক্ষ্য বাড়ে', () {
      // মোট ৮০০০, জমা ০, বাকি ১০ দিন => দিনে ৮০০
      expect(
        dailySavingsTarget(
            totalPoisha: 800000,
            savedBeforeTodayPoisha: 0,
            daysLeftIncludingToday: 10),
        80000,
      );
      // জমা ৪০০০, বাকি ২ দিন => দিনে ২০০০
      expect(
        dailySavingsTarget(
            totalPoisha: 800000,
            savedBeforeTodayPoisha: 400000,
            daysLeftIncludingToday: 2),
        200000,
      );
      expect(
        dailySavingsTarget(
            totalPoisha: 800000,
            savedBeforeTodayPoisha: 800000,
            daysLeftIncludingToday: 2),
        0,
      );
    });

    test('সাপ্তাহিক ও মাসিক চক্র', () {
      const weekly = SavingsGoal(
          name: 'কিস্তি',
          totalPoisha: 100000,
          cycle: CycleType.weekly,
          startValue: 6); // শনিবার শুরু
      // ২০২৭-০১-০২ শনিবার
      final w = currentCycle(weekly, DateTime(2027, 1, 2));
      expect(w.dayIndex, 1);
      expect(w.totalDays, 7);

      const monthly = SavingsGoal(
          name: 'ভাড়া',
          totalPoisha: 800000,
          cycle: CycleType.monthly,
          startValue: 16);
      final m = currentCycle(monthly, DateTime(2027, 1, 10));
      expect(m.start, DateTime(2026, 12, 16));
      expect(m.dueDate, DateTime(2027, 1, 15));
    });
  });

  group('ডেলিভারি হিসাব', () {
    test('লাভ ও ম্যানের ব্যালেন্স', () {
      final order = DeliveryOrder(
        manId: 1,
        date: DateTime(2027, 1, 1),
        place: 'মিরপুর',
        collectionPoisha: 100000, // ১০০০
        chargePoisha: 6000, // ৬০
        pays: const [
          RestaurantPay(
              restaurant: 'A', amountPoisha: 70000, paidByMan: true),
          RestaurantPay(
              restaurant: 'B', amountPoisha: 10000, paidByMan: false),
        ],
      );
      expect(order.profitPoisha, 14000); // ১০০০-৮০০-৬০=১৪০
      // ব্যালেন্স: ১০০০-৭০০-৬০=২৪০; জমা ২০০ => ৪০; আমি দিলাম ১০ => ৫০
      final balance = manBalancePoisha(
        orders: [order],
        settlements: [
          Settlement(
              manId: 1,
              isDeposit: true,
              amountPoisha: 20000,
              date: DateTime(2027, 1, 1)),
          Settlement(
              manId: 1,
              isDeposit: false,
              amountPoisha: 1000,
              date: DateTime(2027, 1, 1)),
        ],
      );
      expect(balance, 5000);
    });
  });
}
