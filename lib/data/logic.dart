/// হিসাবের মূল সূত্রগুলো — বিশুদ্ধ ফাংশন, unit test করা যায়।
library;

import 'models.dart';

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// দৈনিক বাজার বাজেটের এক দিনের হিসাব।
class BazarDay {
  const BazarDay({
    required this.date,
    required this.budgetPoisha,
    required this.spentPoisha,
  });
  final DateTime date;
  final int budgetPoisha; // ক্যারি-ওভারসহ সেদিনের বাজেট
  final int spentPoisha;
  int get remainingPoisha => budgetPoisha - spentPoisha;
}

/// ক্যারি-ওভারসহ বাজার বাজেট: মাসের ১ তারিখ থেকে আজ পর্যন্ত।
/// আজকের বাজেট = দৈনিক বরাদ্দ + আগের দিনগুলোর জমা বাকি/ঘাটতি।
List<BazarDay> bazarBudgetDays({
  required int dailyAllocationPoisha,
  required Map<DateTime, int> spentByDay,
  required DateTime today,
}) {
  final end = dayOnly(today);
  var cursor = DateTime(end.year, end.month, 1);
  var carry = 0;
  final days = <BazarDay>[];
  while (!cursor.isAfter(end)) {
    final budget = dailyAllocationPoisha + carry;
    final spent = spentByDay[cursor] ?? 0;
    days.add(BazarDay(date: cursor, budgetPoisha: budget, spentPoisha: spent));
    carry = budget - spent;
    cursor = cursor.add(const Duration(days: 1));
  }
  return days;
}

/// জমা খাতের চলতি চক্রের তথ্য।
class CycleInfo {
  const CycleInfo({
    required this.start,
    required this.endExclusive,
    required this.dayIndex, // চক্রের কততম দিন (১ থেকে)
    required this.totalDays,
  });
  final DateTime start;
  final DateTime endExclusive;
  final int dayIndex;
  final int totalDays;
  int get daysLeftIncludingToday => totalDays - dayIndex + 1;
  DateTime get dueDate => endExclusive.subtract(const Duration(days: 1));
}

/// আজ কোন চক্রে পড়ে তা বের করে।
/// সাপ্তাহিক: startValue = বার (সোম=1 ... রবি=7), চক্র ৭ দিন।
/// মাসিক: startValue = তারিখ 1-28, চক্র সেই তারিখ থেকে পরের মাসের আগের দিন।
CycleInfo currentCycle(SavingsGoal goal, DateTime today) {
  final t = dayOnly(today);
  if (goal.cycle == CycleType.weekly) {
    final diff = (t.weekday - goal.startValue) % 7;
    final start = t.subtract(Duration(days: diff));
    return CycleInfo(
      start: start,
      endExclusive: start.add(const Duration(days: 7)),
      dayIndex: diff + 1,
      totalDays: 7,
    );
  }
  final day = goal.startValue.clamp(1, 28);
  final DateTime start;
  if (t.day >= day) {
    start = DateTime(t.year, t.month, day);
  } else {
    start = DateTime(t.year, t.month - 1, day);
  }
  final end = DateTime(start.year, start.month + 1, day);
  return CycleInfo(
    start: start,
    endExclusive: end,
    dayIndex: t.difference(start).inDays + 1,
    totalDays: end.difference(start).inDays,
  );
}

/// আজকের দৈনিক জমা লক্ষ্য (catch-up):
/// (মোট দেয় − আজকের আগে জমা) ÷ আজসহ বাকি দিন, ওপরে রাউন্ড।
/// পিছিয়ে পড়লে লক্ষ্য নিজে বেড়ে যায়।
int dailySavingsTarget({
  required int totalPoisha,
  required int savedBeforeTodayPoisha,
  required int daysLeftIncludingToday,
}) {
  final remaining = totalPoisha - savedBeforeTodayPoisha;
  if (remaining <= 0) return 0;
  final days = daysLeftIncludingToday < 1 ? 1 : daysLeftIncludingToday;
  return (remaining + days - 1) ~/ days;
}

/// ম্যানের চলতি ব্যালেন্স:
/// Σ(কালেকশন − ম্যানের দেওয়া রেস্ট. পে − চার্জ) − জমা + আমি যা দিয়েছি।
/// ধনাত্মক = ম্যান আমাকে দেবে, ঋণাত্মক = আমি ম্যানকে দেব।
int manBalancePoisha({
  required List<DeliveryOrder> orders,
  required List<Settlement> settlements,
}) {
  var balance = 0;
  for (final o in orders) {
    balance += o.collectionPoisha - o.manPaidPoisha - o.chargePoisha;
  }
  for (final s in settlements) {
    balance += s.isDeposit ? -s.amountPoisha : s.amountPoisha;
  }
  return balance;
}
