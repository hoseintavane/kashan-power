import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'models.dart';
import 'seed.dart';
import 'services.dart';
import 'util.dart';

enum Period { daily, weekly, monthly }

class Bucket {
  final String label;
  final double value;
  final DateTime start;
  final DateTime end;
  Bucket(this.label, this.value, this.start, this.end);
}

class DashAlert {
  final String title;
  final String body;
  final int level; // 0 info, 1 warning, 2 success
  DashAlert(this.title, this.body, this.level);
}

class AppState extends ChangeNotifier {
  AppState(this.store, this.notifier);

  final Store store;
  final NotificationService notifier;

  bool loaded = false;
  bool online = true;
  bool syncing = false;
  bool secureStorageOk = true;
  String? lastSyncMessage;

  List<UserAccount> users = [];
  List<Reading> readings = [];
  List<Challenge> challenges = [];
  List<Completion> completions = [];
  List<Article> articles = [];
  List<AlertMsg> alerts = [];
  Tariff tariff = Tariff();
  List<ApiKey> apiKeys = [];
  String apiBase = '';
  UserAccount? current;

  int _fails = 0;
  DateTime? _lockUntil;

  // ---------------------------------------------------------------- loading
  List<T> _readRecs<T>(String key, T Function(Map<String, dynamic>) from) {
    final out = <T>[];
    for (final m in store.readList(key)) {
      try {
        out.add(from(m));
      } catch (e) {
        debugPrint('skip corrupt record in $key: $e');
      }
    }
    return out;
  }

  Future<void> load() async {
    users = _readRecs('users', UserAccount.fromJson);
    readings = _readRecs('readings', Reading.fromJson);
    challenges = _readRecs('challenges', Challenge.fromJson);
    completions = _readRecs('completions', Completion.fromJson);
    articles = _readRecs('articles', Article.fromJson);
    alerts = _readRecs('alerts', AlertMsg.fromJson);
    final t = store.readMap('tariff');
    if (t != null) {
      try {
        tariff = Tariff.fromJson(t);
      } catch (_) {
        tariff = Tariff();
      }
    }
    apiBase = store.getString('api_base') ?? '';
    final raw = await store.secureRead('api_keys');
    if (raw != null) {
      try {
        apiKeys = (jsonDecode(raw) as List)
            .map((e) => ApiKey.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {
        apiKeys = [];
      }
    }

    if (!store.getBool('seeded')) {
      challenges.addAll(seedChallenges());
      articles.addAll(seedArticles());
      await _saveList('challenges', challenges);
      await _saveList('articles', articles);
      await store.setBool('seeded', true);
    }

    final sid = store.getString('session');
    if (sid != null) {
      for (final u in users) {
        if (u.id == sid) current = u;
      }
    }
    loaded = true;
    notifyListeners();
    if (current != null) unawaited(rescheduleReminders());
  }

  Future<void> _saveList(String key, List<Rec> list) =>
      store.writeList(key, list.map((e) => e.toJson()).toList());

  Future<void> _commit(String key, List<Rec> list, {bool sync = true}) async {
    await _saveList(key, list);
    notifyListeners();
    if (sync) unawaited(syncNow(silent: true));
  }

  void setOnline(bool v) {
    if (online == v) return;
    online = v;
    notifyListeners();
    if (v) unawaited(syncNow(silent: true));
  }

  // ------------------------------------------------------------------- auth
  bool get hasAdmin => users.any((u) => u.isAdmin);
  bool get isAdmin => current?.isAdmin == true;
  String get themeId => current?.themeId ?? 'green';

  String? _validateIdentity(
      String first, String last, String contact, String? pass, String? pass2,
      {String? ignoreUserId}) {
    if (first.trim().isEmpty || last.trim().isEmpty) {
      return 'نام و نام خانوادگی را وارد کنید.';
    }
    final c = normalizeContact(contact);
    if (c == null) return 'ایمیل یا شماره موبایل (۰۹xxxxxxxxx) معتبر وارد کنید.';
    if (users.any((u) => u.contact == c && u.id != ignoreUserId)) {
      return 'این ایمیل/شماره قبلاً ثبت شده است.';
    }
    if (pass != null) {
      if (pass.length < 6) return 'رمز عبور حداقل ۶ کاراکتر باشد.';
      if (pass != pass2) return 'رمز عبور و تکرار آن یکسان نیستند.';
    }
    return null;
  }

  Future<String?> _createAccount(String first, String last, String contact,
      String pass, String pass2, String role) async {
    final err = _validateIdentity(first, last, contact, pass, pass2);
    if (err != null) return err;
    final salt = Security.newSalt();
    final u = UserAccount(
      id: newId(),
      firstName: first.trim(),
      lastName: last.trim(),
      contact: normalizeContact(contact)!,
      salt: salt,
      passHash: Security.hash(pass, salt),
      role: role,
    );
    users.add(u);
    await _saveList('users', users);
    current = u;
    await store.setString('session', u.id);
    notifyListeners();
    unawaited(rescheduleReminders());
    return null;
  }

  Future<String?> register(String first, String last, String contact,
      String pass, String pass2) =>
      _createAccount(first, last, contact, pass, pass2, 'user');

  /// Allowed only while no admin exists on this device.
  Future<String?> createFirstAdmin(String first, String last, String contact,
      String pass, String pass2) async {
    if (hasAdmin) return 'مدیر قبلاً ایجاد شده است.';
    return _createAccount(first, last, contact, pass, pass2, 'admin');
  }

  Future<String?> login(String contact, String pass,
      {required bool adminLogin}) async {
    final now = DateTime.now();
    if (_lockUntil != null && now.isBefore(_lockUntil!)) {
      final s = _lockUntil!.difference(now).inSeconds + 1;
      return 'تلاش‌های ناموفق زیاد بود. ${faDigits(s)} ثانیه دیگر دوباره تلاش کنید.';
    }
    final c = normalizeContact(contact);
    UserAccount? found;
    if (c != null) {
      for (final u in users) {
        if (u.contact == c) found = u;
      }
    }
    if (found == null || Security.hash(pass, found.salt) != found.passHash) {
      _fails++;
      if (_fails >= 5) {
        _fails = 0;
        _lockUntil = now.add(const Duration(seconds: 30));
      }
      return 'ایمیل/شماره یا رمز عبور اشتباه است.';
    }
    if (adminLogin && !found.isAdmin) {
      return 'ایمیل/شماره یا رمز عبور اشتباه است.';
    }
    if (!adminLogin && found.isAdmin) {
      return 'حساب مدیر فقط از بخش «ورود مدیر» وارد می‌شود.';
    }
    _fails = 0;
    current = found;
    await store.setString('session', found.id);
    notifyListeners();
    unawaited(rescheduleReminders());
    return null;
  }

  Future<void> logout() async {
    current = null;
    await store.remove('session');
    await notifier.cancelReminders();
    notifyListeners();
  }

  Future<String?> updateProfile(String first, String last, String contact) async {
    final u = current;
    if (u == null) return 'ابتدا وارد شوید.';
    final err = _validateIdentity(first, last, contact, null, null,
        ignoreUserId: u.id);
    if (err != null) return err;
    u.firstName = first.trim();
    u.lastName = last.trim();
    u.contact = normalizeContact(contact)!;
    u.updatedAt = nowMs();
    await _saveList('users', users);
    notifyListeners();
    return null;
  }

  Future<String?> changePassword(String oldPass, String newPass, String newPass2) async {
    final u = current;
    if (u == null) return 'ابتدا وارد شوید.';
    if (Security.hash(oldPass, u.salt) != u.passHash) {
      return 'رمز فعلی اشتباه است.';
    }
    if (newPass.length < 6) return 'رمز جدید حداقل ۶ کاراکتر باشد.';
    if (newPass != newPass2) return 'رمز جدید و تکرار آن یکسان نیستند.';
    u.salt = Security.newSalt();
    u.passHash = Security.hash(newPass, u.salt);
    u.updatedAt = nowMs();
    await _saveList('users', users);
    notifyListeners();
    return null;
  }

  Future<void> setTheme(String id) async {
    final u = current;
    if (u == null) return;
    u.themeId = id;
    u.updatedAt = nowMs();
    await _saveList('users', users);
    notifyListeners();
  }

  // --------------------------------------------------------------- readings
  List<Reading> get myReadings {
    final u = current;
    if (u == null) return [];
    final l = readings.where((r) => r.userId == u.id && !r.deleted).toList();
    l.sort((a, b) => b.date.compareTo(a.date));
    return l;
  }

  Future<String?> addReading(DateTime date, double kwh) async {
    final u = current;
    if (u == null) return 'ابتدا وارد شوید.';
    if (kwh <= 0 || kwh > 5000) return 'مقدار مصرف باید بین ۰ و ۵۰۰۰ کیلووات‌ساعت باشد.';
    final d = dayOnly(date);
    if (d.isAfter(dayOnly(DateTime.now()))) return 'تاریخ آینده مجاز نیست.';
    final key = dateKey(d);
    Reading? existing;
    for (final r in readings) {
      if (r.userId == u.id && r.date == key && !r.deleted) existing = r;
    }
    if (existing != null) {
      existing.kwh = kwh;
      existing.updatedAt = nowMs();
    } else {
      readings.add(Reading(id: newId(), userId: u.id, date: key, kwh: kwh));
    }
    await _commit('readings', readings);
    return null;
  }

  Future<void> deleteReading(Reading r) async {
    r.deleted = true;
    r.updatedAt = nowMs();
    await _commit('readings', readings);
  }

  double sumRange(DateTime from, DateTime to) {
    final a = dateKey(from);
    final b = dateKey(to);
    var s = 0.0;
    for (final r in myReadings) {
      if (r.date.compareTo(a) >= 0 && r.date.compareTo(b) <= 0) s += r.kwh;
    }
    return s;
  }

  ({DateTime start, DateTime end}) currentJalaliMonth() {
    final j = jalaliOf(DateTime.now());
    return _jalaliMonthRange(j[0], j[1]);
  }

  ({DateTime start, DateTime end}) _jalaliMonthRange(int jy, int jm) {
    final g = toGregorian(jy, jm, 1);
    final ny = jm == 12 ? jy + 1 : jy;
    final nm = jm == 12 ? 1 : jm + 1;
    final n = toGregorian(ny, nm, 1);
    final start = DateTime(g[0], g[1], g[2]);
    final end = DateTime(n[0], n[1], n[2]).subtract(const Duration(days: 1));
    return (start: start, end: DateTime(end.year, end.month, end.day));
  }

  double get monthKwh {
    final r = currentJalaliMonth();
    return sumRange(r.start, r.end);
  }

  double get todayKwh {
    final t = dayOnly(DateTime.now());
    return sumRange(t, t);
  }

  List<Bucket> buckets(Period p) {
    final today = dayOnly(DateTime.now());
    final out = <Bucket>[];
    switch (p) {
      case Period.daily:
        for (var i = 6; i >= 0; i--) {
          final d = today.subtract(Duration(days: i));
          final j = jalaliOf(d);
          out.add(Bucket(faDigits('${j[2]} ${jalaliMonths[j[1] - 1]}'),
              sumRange(d, d), d, d));
        }
        break;
      case Period.weekly:
        final sinceSat = (today.weekday + 1) % 7;
        final thisWeek = today.subtract(Duration(days: sinceSat));
        for (var i = 7; i >= 0; i--) {
          final s = thisWeek.subtract(Duration(days: 7 * i));
          final e = s.add(const Duration(days: 6));
          final j = jalaliOf(s);
          out.add(Bucket(faDigits('${j[2]} ${jalaliMonths[j[1] - 1]}'),
              sumRange(s, e), s, e));
        }
        break;
      case Period.monthly:
        final j = jalaliOf(today);
        var jy = j[0];
        var jm = j[1];
        final tmp = <Bucket>[];
        for (var i = 0; i < 6; i++) {
          final r = _jalaliMonthRange(jy, jm);
          tmp.add(Bucket(jalaliMonths[jm - 1], sumRange(r.start, r.end),
              r.start, r.end));
          jm--;
          if (jm < 1) {
            jm = 12;
            jy--;
          }
        }
        out.addAll(tmp.reversed);
        break;
    }
    return out;
  }

  List<DashAlert> dashAlerts() {
    final out = <DashAlert>[];
    final u = current;
    if (u == null) return out;
    if (u.reminderEnabled) {
      out.add(DashAlert('یادآوری قبض فعال است',
          'روز ${faDigits(u.reminderDay)} هر ماه شمسی، ساعت ${faDigits(u.reminderHour.toString().padLeft(2, '0'))}:${faDigits(u.reminderMinute.toString().padLeft(2, '0'))}', 2));
    } else {
      out.add(DashAlert('یادآوری قبض غیرفعال است',
          'برای دریافت یادآوری پرداخت قبض، از بخش هشدارها آن را فعال کنید.', 1));
    }
    final b = buckets(Period.daily);
    final cur = b.fold<double>(0, (s, e) => s + e.value);
    final prevEnd = dayOnly(DateTime.now()).subtract(const Duration(days: 7));
    final prev = sumRange(prevEnd.subtract(const Duration(days: 6)), prevEnd);
    if (prev > 0 && cur > prev * 1.2) {
      out.add(DashAlert('افزایش مصرف',
          'مصرف ۷ روز اخیر ${faDigits(((cur / prev - 1) * 100).round())}٪ بیشتر از ۷ روز قبل از آن ثبت شده است.', 1));
    } else if (prev > 0 && cur < prev * 0.9) {
      out.add(DashAlert('کاهش مصرف',
          'مصرف ۷ روز اخیر ${faDigits(((1 - cur / prev) * 100).round())}٪ کمتر از ۷ روز قبل از آن است.', 2));
    }
    final admin = alerts.where((a) => !a.deleted).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    for (final a in admin.take(3)) {
      out.add(DashAlert(a.title, a.body, 0));
    }
    return out;
  }

  // ------------------------------------------------------------- challenges
  List<Challenge> get activeChallenges =>
      challenges.where((c) => !c.deleted && c.active).toList();

  List<Completion> get myCompletions {
    final u = current;
    if (u == null) return [];
    final l = completions.where((c) => c.userId == u.id && !c.deleted).toList();
    l.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return l;
  }

  int get myPoints => myCompletions.fold<int>(0, (s, c) => s + c.points);

  int pointsOf(String userId) => completions
      .where((c) => c.userId == userId && !c.deleted)
      .fold<int>(0, (s, c) => s + c.points);

  bool completedToday(Challenge ch) {
    final k = dateKey(DateTime.now());
    return myCompletions.any((c) => c.challengeId == ch.id && c.date == k);
  }

  /// Returns earned points, or throws a String message on failure.
  Future<int> completeChallenge(Challenge ch) async {
    final u = current;
    if (u == null) throw 'ابتدا وارد شوید.';
    if (!ch.active || ch.deleted) throw 'این چالش دیگر فعال نیست.';
    if (completedToday(ch)) throw 'این چالش را امروز قبلاً ثبت کرده‌اید.';
    completions.add(Completion(
        id: newId(),
        userId: u.id,
        challengeId: ch.id,
        date: dateKey(DateTime.now()),
        points: ch.points));
    await _commit('completions', completions);
    return ch.points;
  }

  // ------------------------------------------------------------- admin CRUD
  String? _needAdmin() => isAdmin ? null : 'دسترسی مدیر لازم است.';

  Future<String?> saveChallenge(Challenge? existing, String title, String desc,
      int points, bool active) async {
    final e = _needAdmin();
    if (e != null) return e;
    if (title.trim().isEmpty) return 'عنوان را وارد کنید.';
    if (points <= 0 || points > 1000) return 'امتیاز باید بین ۱ تا ۱۰۰۰ باشد.';
    if (existing == null) {
      challenges.add(Challenge(
          id: newId(), title: title.trim(), description: desc.trim(), points: points, active: active));
    } else {
      existing.title = title.trim();
      existing.description = desc.trim();
      existing.points = points;
      existing.active = active;
      existing.updatedAt = nowMs();
    }
    await _commit('challenges', challenges);
    return null;
  }

  Future<String?> deleteChallenge(Challenge c) async {
    final e = _needAdmin();
    if (e != null) return e;
    c.deleted = true;
    c.updatedAt = nowMs();
    await _commit('challenges', challenges);
    return null;
  }

  List<Article> get liveArticles => articles.where((a) => !a.deleted).toList();

  Future<String?> saveArticle(
      Article? existing, String title, String category, String body) async {
    final e = _needAdmin();
    if (e != null) return e;
    if (title.trim().isEmpty || body.trim().isEmpty) {
      return 'عنوان و متن را وارد کنید.';
    }
    final cat = category.trim().isEmpty ? 'عمومی' : category.trim();
    if (existing == null) {
      articles.add(Article(id: newId(), title: title.trim(), category: cat, body: body.trim()));
    } else {
      existing.title = title.trim();
      existing.category = cat;
      existing.body = body.trim();
      existing.updatedAt = nowMs();
    }
    await _commit('articles', articles);
    return null;
  }

  Future<String?> deleteArticle(Article a) async {
    final e = _needAdmin();
    if (e != null) return e;
    a.deleted = true;
    a.updatedAt = nowMs();
    await _commit('articles', articles);
    return null;
  }

  Future<String?> saveAlert(AlertMsg? existing, String title, String body) async {
    final e = _needAdmin();
    if (e != null) return e;
    if (title.trim().isEmpty || body.trim().isEmpty) {
      return 'عنوان و متن هشدار را وارد کنید.';
    }
    if (existing == null) {
      alerts.add(AlertMsg(id: newId(), title: title.trim(), body: body.trim()));
    } else {
      existing.title = title.trim();
      existing.body = body.trim();
      existing.updatedAt = nowMs();
    }
    await _commit('alerts', alerts);
    return null;
  }

  Future<String?> deleteAlert(AlertMsg a) async {
    final e = _needAdmin();
    if (e != null) return e;
    a.deleted = true;
    a.updatedAt = nowMs();
    await _commit('alerts', alerts);
    return null;
  }

  Future<String?> saveTariff(List<TariffTier> tiers, double taxPercent,
      String source, String unit) async {
    final e = _needAdmin();
    if (e != null) return e;
    if (tiers.isEmpty) return 'حداقل یک پله تعرفه لازم است.';
    final sorted = [...tiers]..sort((a, b) => a.from.compareTo(b.from));
    if (sorted.first.from != 0) return 'پله اول باید از صفر شروع شود.';
    for (var i = 0; i < sorted.length; i++) {
      final t = sorted[i];
      if (t.price < 0) return 'قیمت نمی‌تواند منفی باشد.';
      final last = i == sorted.length - 1;
      if (t.to == null && !last) return 'فقط آخرین پله می‌تواند بدون سقف باشد.';
      if (t.to != null && t.to! <= t.from) return 'سقف هر پله باید از شروع آن بیشتر باشد.';
      if (!last && sorted[i + 1].from != t.to) {
        return 'پله‌ها باید پیوسته باشند (سقف هر پله = شروع پله بعد).';
      }
    }
    if (taxPercent < 0 || taxPercent > 100) return 'درصد مالیات/عوارض نامعتبر است.';
    tariff = Tariff(
        tiers: sorted,
        taxPercent: taxPercent,
        source: source.trim(),
        unit: unit.trim().isEmpty ? 'تومان' : unit.trim(),
        updatedAt: nowMs());
    await store.writeMap('tariff', tariff.toJson());
    notifyListeners();
    unawaited(syncNow(silent: true));
    return null;
  }

  Future<String?> setUserRole(UserAccount u, bool admin) async {
    final e = _needAdmin();
    if (e != null) return e;
    if (u.id == current?.id) return 'نقش حساب خودتان را نمی‌توانید تغییر دهید.';
    u.role = admin ? 'admin' : 'user';
    u.updatedAt = nowMs();
    await _saveList('users', users);
    notifyListeners();
    return null;
  }

  Future<String?> deleteUser(UserAccount u) async {
    final e = _needAdmin();
    if (e != null) return e;
    if (u.id == current?.id) return 'حساب خودتان را نمی‌توانید حذف کنید.';
    users.removeWhere((x) => x.id == u.id);
    readings.removeWhere((x) => x.userId == u.id);
    completions.removeWhere((x) => x.userId == u.id);
    await _saveList('users', users);
    await _saveList('readings', readings);
    await _saveList('completions', completions);
    notifyListeners();
    return null;
  }

  // ---------------------------------------------------------------- reminders
  Future<String?> setReminder(
      bool enabled, int day, int hour, int minute) async {
    final u = current;
    if (u == null) return 'ابتدا وارد شوید.';
    if (day < 1 || day > 29) return 'روز باید بین ۱ تا ۲۹ باشد.';
    u.reminderEnabled = enabled;
    u.reminderDay = day;
    u.reminderHour = hour;
    u.reminderMinute = minute;
    u.updatedAt = nowMs();
    await _saveList('users', users);
    notifyListeners();
    if (!enabled) {
      await notifier.cancelReminders();
      return null;
    }
    final granted = await notifier.requestPermission();
    if (!granted) {
      return 'تنظیمات ذخیره شد، اما مجوز اعلان داده نشده است؛ مجوز اعلان را از تنظیمات اندروید فعال کنید.';
    }
    final n = await notifier.scheduleReminders(day, hour, minute);
    if (n == 0) return 'زمان‌بندی اعلان انجام نشد.';
    return null;
  }

  Future<void> rescheduleReminders() async {
    final u = current;
    if (u == null || !u.reminderEnabled || u.isAdmin) return;
    await notifier.scheduleReminders(u.reminderDay, u.reminderHour, u.reminderMinute);
  }

  // ------------------------------------------------------------------ API keys
  ApiKey? get activeKey {
    for (final k in apiKeys) {
      if (k.active) return k;
    }
    return null;
  }

  Future<bool> _persistKeys() async {
    final ok = await store.secureWrite(
        'api_keys', jsonEncode(apiKeys.map((k) => k.toJson()).toList()));
    secureStorageOk = ok;
    notifyListeners();
    return ok;
  }

  Future<String?> saveApiKey(ApiKey? existing, String name, String value) async {
    final e = _needAdmin();
    if (e != null) return e;
    if (name.trim().isEmpty || value.trim().isEmpty) {
      return 'نام و مقدار کلید را وارد کنید.';
    }
    final backup = apiKeys.map((k) => ApiKey.fromJson(k.toJson())).toList();
    if (existing == null) {
      apiKeys.add(ApiKey(
          id: newId(),
          name: name.trim(),
          value: value.trim(),
          active: apiKeys.isEmpty));
    } else {
      existing.name = name.trim();
      existing.value = value.trim();
    }
    if (!await _persistKeys()) {
      apiKeys = backup;
      notifyListeners();
      return 'ذخیره امن کلید در دستگاه ممکن نشد.';
    }
    return null;
  }

  Future<String?> activateApiKey(ApiKey k) async {
    final e = _needAdmin();
    if (e != null) return e;
    for (final x in apiKeys) {
      x.active = x.id == k.id;
    }
    await _persistKeys();
    return null;
  }

  Future<String?> deleteApiKey(ApiKey k) async {
    final e = _needAdmin();
    if (e != null) return e;
    apiKeys.removeWhere((x) => x.id == k.id);
    if (apiKeys.isNotEmpty && !apiKeys.any((x) => x.active)) {
      apiKeys.first.active = true;
    }
    await _persistKeys();
    return null;
  }

  Future<String?> saveApiBase(String url) async {
    final e = _needAdmin();
    if (e != null) return e;
    var u = url.trim();
    while (u.endsWith('/')) {
      u = u.substring(0, u.length - 1);
    }
    if (u.isNotEmpty) {
      final uri = Uri.tryParse(u);
      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        return 'آدرس سرور باید معتبر و با https شروع شود.';
      }
    }
    apiBase = u;
    await store.setString('api_base', u);
    notifyListeners();
    return null;
  }

  // ---------------------------------------------------------------------- sync
  int get lastSync => store.getInt('last_sync') ?? 0;

  int get pendingChanges {
    final s = lastSync;
    var n = 0;
    n += readings.where((r) => r.updatedAt > s).length;
    n += completions.where((r) => r.updatedAt > s).length;
    n += challenges.where((r) => r.updatedAt > s).length;
    n += articles.where((r) => r.updatedAt > s).length;
    n += alerts.where((r) => r.updatedAt > s).length;
    if (tariff.updatedAt > s) n++;
    return n;
  }

  bool get syncConfigured => apiBase.isNotEmpty && activeKey != null;

  List<T> _merge<T extends Rec>(
      List<T> local, dynamic incoming, T Function(Map<String, dynamic>) from) {
    if (incoming is! List) return local;
    for (final raw in incoming) {
      try {
        final item = from(Map<String, dynamic>.from(raw as Map));
        final i = local.indexWhere((x) => x.id == item.id);
        if (i < 0) {
          local.add(item);
        } else if (item.updatedAt > local[i].updatedAt) {
          local[i] = item;
        }
      } catch (e) {
        debugPrint('skip bad incoming record: $e');
      }
    }
    return local;
  }

  void _dedupeReadings() {
    final seen = <String, Reading>{};
    for (final r in readings.where((r) => !r.deleted)) {
      final k = '${r.userId}|${r.date}';
      final o = seen[k];
      if (o == null) {
        seen[k] = r;
      } else if (r.updatedAt >= o.updatedAt) {
        o.deleted = true;
        o.updatedAt = nowMs();
        seen[k] = r;
      } else {
        r.deleted = true;
        r.updatedAt = nowMs();
      }
    }
  }

  /// Pushes local changes and pulls remote ones. Nothing is ever hard-deleted
  /// during sync; deletions travel as tombstones (deleted=true).
  Future<String> syncNow({bool silent = false}) async {
    String done(String m) {
      lastSyncMessage = m;
      syncing = false;
      notifyListeners();
      return m;
    }

    if (syncing) return 'همگام‌سازی در حال انجام است.';
    if (!online) {
      return silent
          ? ''
          : done('اینترنت متصل نیست. تغییرات در دستگاه ذخیره شده و پس از اتصال همگام می‌شوند.');
    }
    final key = activeKey;
    if (key == null || apiBase.isEmpty) {
      return silent
          ? ''
          : done('سرور یا کلید API تنظیم نشده است؛ داده‌ها فقط روی همین دستگاه ذخیره می‌شوند. (مدیر از بخش «مدیریت API» تنظیم کند.)');
    }
    syncing = true;
    notifyListeners();
    final startedAt = nowMs();
    final since = lastSync;
    try {
      final payload = jsonEncode({
        'since': since,
        'changes': {
          'readings': readings.where((x) => x.updatedAt > since).map((x) => x.toJson()).toList(),
          'completions': completions.where((x) => x.updatedAt > since).map((x) => x.toJson()).toList(),
          'challenges': challenges.where((x) => x.updatedAt > since).map((x) => x.toJson()).toList(),
          'articles': articles.where((x) => x.updatedAt > since).map((x) => x.toJson()).toList(),
          'alerts': alerts.where((x) => x.updatedAt > since).map((x) => x.toJson()).toList(),
          if (tariff.updatedAt > since) 'tariff': tariff.toJson(),
        },
      });
      final res = await http
          .post(
            Uri.parse('$apiBase/sync'),
            headers: {
              'Content-Type': 'application/json; charset=utf-8',
              'Authorization': 'Bearer ${key.value}',
            },
            body: payload,
          )
          .timeout(const Duration(seconds: 20));
      if (res.statusCode == 401 || res.statusCode == 403) {
        return done('کلید API پذیرفته نشد (کد ${faDigits(res.statusCode)}).');
      }
      if (res.statusCode != 200) {
        return done('پاسخ ناموفق از سرور (کد ${faDigits(res.statusCode)}).');
      }
      final j = jsonDecode(utf8.decode(res.bodyBytes));
      final ch = (j is Map ? j['changes'] : null);
      if (ch is Map) {
        readings = _merge(readings, ch['readings'], Reading.fromJson);
        completions = _merge(completions, ch['completions'], Completion.fromJson);
        challenges = _merge(challenges, ch['challenges'], Challenge.fromJson);
        articles = _merge(articles, ch['articles'], Article.fromJson);
        alerts = _merge(alerts, ch['alerts'], AlertMsg.fromJson);
        final t = ch['tariff'];
        if (t is Map) {
          final nt = Tariff.fromJson(Map<String, dynamic>.from(t));
          if (nt.updatedAt > tariff.updatedAt) {
            tariff = nt;
            await store.writeMap('tariff', tariff.toJson());
          }
        }
        _dedupeReadings();
        await _saveList('readings', readings);
        await _saveList('completions', completions);
        await _saveList('challenges', challenges);
        await _saveList('articles', articles);
        await _saveList('alerts', alerts);
      }
      await store.setInt('last_sync', startedAt);
      return done('همگام‌سازی با موفقیت انجام شد.');
    } on TimeoutException {
      return done('پاسخ سرور دیر رسید؛ بعداً دوباره تلاش می‌شود.');
    } catch (e) {
      debugPrint('sync failed: $e');
      return done('همگام‌سازی ناموفق بود؛ تغییرات روی دستگاه محفوظ است.');
    }
  }
}
