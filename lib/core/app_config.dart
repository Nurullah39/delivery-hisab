/// অ্যাপের পরিচয় এক জায়গায়।
/// নাম: ডেলিভারি হিসাব (Delivery Hisab) — ব্যবহারকারী বেছেছেন
/// ১ জানুয়ারি ২০২৭।
abstract final class AppConfig {
  static const appName = 'ডেলিভারি হিসাব';
  static const appNameEn = 'Delivery Hisab';
  static const tagline = 'বাজার, জমা ও ডেলিভারির হিসাব';
  static const packageName = 'delivery_hisab';

  /// applicationId: com.ordernao.deliveryhisab (ব্যবহারকারী পরে
  /// বদলাতে চাইলে প্রকাশের আগেই বদলাতে হবে)।
  /// Play Store-এ একবার প্রকাশ হলে এটি আর বদলানো যায় না।
  static const applicationId = 'com.ordernao.deliveryhisab';
  static const backupAppKey = 'delivery_hisab';
  static const databaseName = 'delivery_hisab.db';
}
