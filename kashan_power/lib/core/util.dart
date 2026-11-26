import 'dart:math';

String newId() =>
    '${DateTime.now().microsecondsSinceEpoch}${Random().nextInt(99999)}';

int nowMs() => DateTime.now().millisecondsSinceEpoch;

const _en = '0123456789';
const _fa = '۰۱۲۳۴۵۶۷۸۹';
const _ar = '٠١٢٣٤٥٦٧٨٩';

String faDigits(Object v) {
  var s = v.toString();
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(_en[i], _fa[i]);
  }
  return s;
}

/// Converts Persian/Arabic digits and separators to a plain latin number string.
String latinDigits(String s) {
  var r = s;
  for (var i = 0; i < 10; i++) {
    r = r.replaceAll(_fa[i], _en[i]).replaceAll(_ar[i], _en[i]);
  }
  return r
      .replaceAll('٫', '.')
      .replaceAll('٬', '')
      .replaceAll(',', '')
      .replaceAll('،', '')
      .trim();
}

double? parseNum(String s) => double.tryParse(latinDigits(s));

String fmtNum(num v, {int decimals = 0}) {
  final s = v.toStringAsFixed(decimals);
  final parts = s.split('.');
  var ip = parts[0];
  final neg = ip.startsWith('-');
  if (neg) ip = ip.substring(1);
  final b = StringBuffer();
  for (var i = 0; i < ip.length; i++) {
    if (i > 0 && (ip.length - i) % 3 == 0) b.write('٬');
    b.write(ip[i]);
  }
  var out = (neg ? '-' : '') + b.toString();
  if (parts.length > 1) out += '٫${parts[1]}';
  return faDigits(out);
}

String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseKey(String k) {
  final p = k.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

const jalaliMonths = [
  'فروردین',
  'اردیبهشت',
  'خرداد',
  'تیر',
  'مرداد',
  'شهریور',
  'مهر',
  'آبان',
  'آذر',
  'دی',
  'بهمن',
  'اسفند'
];

/// Gregorian -> Jalali [year, month, day].
List<int> toJalali(int gy, int gm, int gd) {
  const gdm = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334];
  final gy2 = gm > 2 ? gy + 1 : gy;
  var days = 355666 +
      (365 * gy) +
      ((gy2 + 3) ~/ 4) -
      ((gy2 + 99) ~/ 100) +
      ((gy2 + 399) ~/ 400) +
      gd +
      gdm[gm - 1];
  var jy = -1595 + (33 * (days ~/ 12053));
  days %= 12053;
  jy += 4 * (days ~/ 1461);
  days %= 1461;
  if (days > 365) {
    jy += (days - 1) ~/ 365;
    days = (days - 1) % 365;
  }
  final jm = days < 186 ? 1 + (days ~/ 31) : 7 + ((days - 186) ~/ 30);
  final jd = 1 + (days < 186 ? days % 31 : (days - 186) % 30);
  return [jy, jm, jd];
}

/// Jalali -> Gregorian [year, month, day].
List<int> toGregorian(int jy, int jm, int jd) {
  final y = jy + 1595;
  var days = -355668 +
      (365 * y) +
      ((y ~/ 33) * 8) +
      (((y % 33) + 3) ~/ 4) +
      jd +
      (jm < 7 ? (jm - 1) * 31 : ((jm - 7) * 30) + 186);
  var gy = 400 * (days ~/ 146097);
  days %= 146097;
  if (days > 36524) {
    days -= 1;
    gy += 100 * (days ~/ 36524);
    days %= 36524;
    if (days >= 365) days += 1;
  }
  gy += 4 * (days ~/ 1461);
  days %= 1461;
  if (days > 365) {
    gy += (days - 1) ~/ 365;
    days = (days - 1) % 365;
  }
  var gd = days + 1;
  final leap = (gy % 4 == 0 && gy % 100 != 0) || gy % 400 == 0;
  final sal = [0, 31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
  var gm = 0;
  for (gm = 0; gm < 13; gm++) {
    if (gd <= sal[gm]) break;
    gd -= sal[gm];
  }
  return [gy, gm, gd];
}

List<int> jalaliOf(DateTime d) => toJalali(d.year, d.month, d.day);

String jalaliStr(DateTime d) {
  final j = jalaliOf(d);
  return faDigits('${j[2]} ${jalaliMonths[j[1] - 1]} ${j[0]}');
}

String jalaliShort(DateTime d) {
  final j = jalaliOf(d);
  return faDigits('${j[0]}/${j[1].toString().padLeft(2, '0')}/${j[2].toString().padLeft(2, '0')}');
}

final _emailRe = RegExp(r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$');
final _phoneRe = RegExp(r'^09\d{9}$');

/// Returns a normalized contact (lowercase email or 09xxxxxxxxx phone) or null.
String? normalizeContact(String raw) {
  final s = latinDigits(raw).replaceAll(' ', '');
  if (_emailRe.hasMatch(s)) return s.toLowerCase();
  if (_phoneRe.hasMatch(s)) return s;
  return null;
}
