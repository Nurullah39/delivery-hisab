/// বাংলা অঙ্ক, টাকার ফরম্যাট ও তারিখের ইউটিলিটি।
/// টাকা সব জায়গায় পয়সায় পূর্ণসংখ্যা (int) হিসেবে থাকে।
library;

const _digits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

/// সেটিংস থেকে বদলানো যায়: true হলে বাংলা অঙ্ক।
bool useBanglaDigits = true;

String toBanglaDigits(String input, {bool? bangla}) {
  if (!(bangla ?? useBanglaDigits)) return input;
  return input.replaceAllMapped(
    RegExp(r'[0-9]'),
    (m) => _digits[int.parse(m.group(0)!)],
  );
}

String _group(int value) {
  final s = value.abs().toString();
  if (s.length <= 3) return s;
  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${parts.join(',')},$last3';
}

/// পয়সা থেকে "৳১,২৫০" (পয়সা থাকলে "৳১,২৫০.৫০")।
String formatTaka(int poisha, {bool sign = false}) {
  final negative = poisha < 0;
  final abs = poisha.abs();
  var text = '৳${_group(abs ~/ 100)}';
  final paisa = abs % 100;
  if (paisa != 0) text += '.${paisa.toString().padLeft(2, '0')}';
  if (negative) {
    text = '-$text';
  } else if (sign) {
    text = '+$text';
  }
  return toBanglaDigits(text);
}

/// ব্যবহারকারীর লেখা টাকা (বাংলা/ইংরেজি অঙ্ক) পয়সায় বদলায়; ভুল হলে null।
int? parseTaka(String input) {
  var s = input.trim().replaceAll('৳', '').replaceAll(',', '');
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(_digits[i], '$i');
  }
  if (s.isEmpty) return null;
  final value = double.tryParse(s);
  if (value == null || value < 0) return null;
  return (value * 100).round();
}

const banglaMonths = [
  'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
  'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
];

const banglaWeekdays = [
  'সোমবার', 'মঙ্গলবার', 'বুধবার', 'বৃহস্পতিবার', 'শুক্রবার', 'শনিবার', 'রবিবার',
];

String formatDate(DateTime? date) {
  if (date == null) return 'তারিখ নেই';
  return toBanglaDigits('${date.day} ${banglaMonths[date.month - 1]} ${date.year}');
}

String formatDateShort(DateTime date) =>
    toBanglaDigits('${date.day}/${date.month}/${date.year}');

String monthLabel(int year, int month) =>
    toBanglaDigits('${banglaMonths[month - 1]} $year');
