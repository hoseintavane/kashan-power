import 'package:flutter_test/flutter_test.dart';
import 'package:kashan_power/core/models.dart';
import 'package:kashan_power/core/services.dart';
import 'package:kashan_power/core/util.dart';

void main() {
  test('Jalali conversion', () {
    expect(toJalali(2026, 11, 26), [1405, 9, 5]);
    expect(toGregorian(1405, 9, 5), [2026, 11, 26]);
    expect(toJalali(2026, 3, 21), [1405, 1, 1]);
  });

  test('contact validation', () {
    expect(normalizeContact('۰۹۱۳۱۲۳۴۵۶۷'), '09131234567');
    expect(normalizeContact('A@B.com'), 'a@b.com');
    expect(normalizeContact('abc'), isNull);
  });

  test('progressive tariff calculation', () {
    final t = Tariff(tiers: [
      TariffTier(from: 0, to: 100, price: 10),
      TariffTier(from: 100, to: 200, price: 20),
      TariffTier(from: 200, to: null, price: 30),
    ], taxPercent: 10);
    final r = t.calculate(250)!;
    expect(r.energy, 100 * 10 + 100 * 20 + 50 * 30);
    expect(r.tax, closeTo(r.energy * 0.1, 1e-9));
    expect(Tariff().calculate(100), isNull);
  });

  test('password hashing is salted and deterministic per salt', () {
    final s1 = Security.newSalt();
    final s2 = Security.newSalt();
    expect(Security.hash('secret1', s1), Security.hash('secret1', s1));
    expect(Security.hash('secret1', s1), isNot(Security.hash('secret1', s2)));
    expect(Security.hash('secret1', s1), isNot(Security.hash('secret2', s1)));
  });
}
