import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../core/util.dart';
import 'common.dart';

class HomeShell extends StatefulWidget {
  final AppState state;
  const HomeShell({super.key, required this.state});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final pages = [
      DashboardPage(state: s, onTab: (i) => setState(() => _tab = i)),
      ChartsPage(state: s),
      ChallengesPage(state: s),
      ProfilePage(state: s),
    ];
    return Scaffold(
      body: SafeArea(child: AnimatedSwitcher(duration: const Duration(milliseconds: 250), child: KeyedSubtree(key: ValueKey(_tab), child: pages[_tab]))),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'داشبورد'),
          NavigationDestination(icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart), label: 'مصرف'),
          NavigationDestination(icon: Icon(Icons.emoji_events_outlined), selectedIcon: Icon(Icons.emoji_events), label: 'چالش‌ها'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'پروفایل'),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ Dashboard
class DashboardPage extends StatelessWidget {
  final AppState state;
  final void Function(int) onTab;
  const DashboardPage({super.key, required this.state, required this.onTab});

  @override
  Widget build(BuildContext context) {
    final u = state.current!;
    final month = state.monthKwh;
    final bill = state.tariff.calculate(month);
    final cs = Theme.of(context).colorScheme;
    final alerts = state.dashAlerts();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('سلام ${u.firstName} 👋', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        Text(jalaliStr(DateTime.now()), style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 14),
        if (!state.online)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              color: cs.tertiaryContainer,
              child: Row(children: [
                const Icon(Icons.cloud_off),
                const SizedBox(width: 10),
                Expanded(child: Text('حالت آفلاین: اطلاعات روی دستگاه ذخیره می‌شود و پس از اتصال اینترنت همگام می‌شود.')),
              ]),
            ),
          ),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.25,
          children: [
            StatCard(icon: Icons.bolt, label: 'مصرف این ماه شمسی', value: '${fmtNum(month, decimals: 1)} kWh', sub: 'امروز: ${fmtNum(state.todayKwh, decimals: 1)} kWh'),
            StatCard(
              icon: Icons.receipt_long,
              label: 'هزینه تخمینی قبض',
              color: cs.secondaryContainer,
              value: bill == null ? 'تعرفه ثبت نشده' : '${fmtNum(bill.total)} ${state.tariff.unit}',
              sub: bill == null ? 'مدیر باید تعرفه را وارد کند' : 'برای مصرف ثبت‌شده تا امروز',
            ),
            StatCard(icon: Icons.stars, label: 'امتیاز شما', color: cs.tertiaryContainer, value: faDigits(state.myPoints), sub: '${faDigits(state.myCompletions.length)} چالش ثبت‌شده'),
            StatCard(icon: Icons.notifications_active_outlined, label: 'هشدارها', color: cs.surfaceContainerHighest, value: faDigits(alerts.length), sub: 'مورد فعال'),
          ],
        ),
        const SectionTitle('دسترسی سریع'),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _Quick(icon: Icons.add_circle_outline, label: 'ثبت مصرف', onTap: () async {
              final ok = await showAddReading(context, state);
              if (ok && context.mounted) showMsg(context, 'مصرف ثبت شد.');
            }),
            _Quick(icon: Icons.calculate_outlined, label: 'ماشین‌حساب', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CalculatorScreen(state: state)))),
            _Quick(icon: Icons.emoji_events_outlined, label: 'چالش‌ها', onTap: () => onTab(2)),
            _Quick(icon: Icons.bar_chart, label: 'نمودار', onTap: () => onTab(1)),
            _Quick(icon: Icons.menu_book_outlined, label: 'آموزش', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => GuideScreen(state: state)))),
            _Quick(icon: Icons.alarm, label: 'هشدارها', onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AlertsScreen(state: state)))),
          ],
        ),
        const SectionTitle('هشدارها و اعلان‌ها'),
        for (final a in alerts)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(a.level == 1 ? Icons.warning_amber_rounded : a.level == 2 ? Icons.check_circle_outline : Icons.info_outline,
                    color: a.level == 1 ? Colors.orange : a.level == 2 ? Colors.green : cs.primary),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text(a.body, style: Theme.of(context).textTheme.bodySmall),
                ])),
              ]),
            ),
          ),
      ],
    );
  }
}

class _Quick extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Quick({required this.icon, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final w = (MediaQuery.of(context).size.width - 32 - 20) / 3;
    return SizedBox(
      width: w,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
        child: Column(children: [
          Icon(icon, size: 28, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(fontSize: 12), textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}

// --------------------------------------------------------------------- Charts
class ChartsPage extends StatefulWidget {
  final AppState state;
  const ChartsPage({super.key, required this.state});
  @override
  State<ChartsPage> createState() => _ChartsPageState();
}

class _ChartsPageState extends State<ChartsPage> {
  Period _p = Period.daily;

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final b = s.buckets(_p);
    final total = b.fold<double>(0, (a, e) => a + e.value);
    final nonZero = b.where((e) => e.value > 0).toList();
    final avg = nonZero.isEmpty ? 0.0 : total / nonZero.length;
    final cur = b.last.value;
    final prev = b[b.length - 2].value;
    final unit = _p == Period.daily ? 'روز' : _p == Period.weekly ? 'هفته' : 'ماه';
    String analysis;
    if (nonZero.isEmpty) {
      analysis = 'هنوز مصرفی در این بازه ثبت نشده است. با دکمه «ثبت مصرف» شروع کنید.';
    } else if (prev <= 0) {
      analysis = 'برای مقایسه، مصرف $unit قبل ثبت نشده است.';
    } else {
      final ch = (cur / prev - 1) * 100;
      analysis = ch >= 0
          ? 'مصرف $unit جاری ${faDigits(ch.abs().round())}٪ بیشتر از $unit قبل است.'
          : 'مصرف $unit جاری ${faDigits(ch.abs().round())}٪ کمتر از $unit قبل است.';
    }
    final readings = s.myReadings.take(20).toList();
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final ok = await showAddReading(context, s);
          if (ok && context.mounted) showMsg(context, 'مصرف ثبت شد.');
        },
        icon: const Icon(Icons.add),
        label: const Text('ثبت مصرف'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
        children: [
          Text('نمودار مصرف', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          SegmentedButton<Period>(
            segments: const [
              ButtonSegment(value: Period.daily, label: Text('روزانه')),
              ButtonSegment(value: Period.weekly, label: Text('هفتگی')),
              ButtonSegment(value: Period.monthly, label: Text('ماهانه')),
            ],
            selected: {_p},
            onSelectionChanged: (v) => setState(() => _p = v.first),
          ),
          const SizedBox(height: 14),
          AppCard(child: BarChart(data: b)),
          const SizedBox(height: 6),
          const Text('روزهای بدون ثبت مصرف، صفر نمایش داده می‌شوند.', style: TextStyle(fontSize: 12)),
          const SectionTitle('مقایسه و تحلیل'),
          Row(children: [
            Expanded(child: StatCard(icon: Icons.today, label: '$unit جاری', value: '${fmtNum(cur, decimals: 1)} kWh')),
            const SizedBox(width: 12),
            Expanded(child: StatCard(icon: Icons.history, label: '$unit قبل', value: '${fmtNum(prev, decimals: 1)} kWh', color: Theme.of(context).colorScheme.secondaryContainer)),
          ]),
          const SizedBox(height: 12),
          AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(analysis, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text('مجموع بازه: ${fmtNum(total, decimals: 1)} kWh · میانگین هر $unit دارای ثبت: ${fmtNum(avg, decimals: 1)} kWh'),
            if (_p != Period.daily) const Text('دوره جاری هنوز کامل نشده است و ممکن است مقایسه را کمتر نشان دهد.', style: TextStyle(fontSize: 12)),
          ])),
          const SectionTitle('آخرین ثبت‌ها'),
          if (readings.isEmpty) const AppCard(child: Text('هنوز مصرفی ثبت نکرده‌اید.')),
          for (final r in readings)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Row(children: [
                  Expanded(child: Text(jalaliStr(parseKey(r.date)))),
                  Text('${fmtNum(r.kwh, decimals: 1)} kWh', style: const TextStyle(fontWeight: FontWeight.bold)),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      if (await confirmDialog(context, 'حذف ثبت مصرف', 'این ثبت حذف شود؟')) {
                        await s.deleteReading(r);
                      }
                    },
                  ),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- Challenges
class ChallengesPage extends StatelessWidget {
  final AppState state;
  const ChallengesPage({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final list = state.activeChallenges;
    final hist = state.myCompletions;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('چالش‌های صرفه‌جویی', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        AppCard(
          color: Theme.of(context).colorScheme.tertiaryContainer,
          child: Row(children: [
            const Icon(Icons.stars, size: 34),
            const SizedBox(width: 12),
            Expanded(child: Text('امتیاز کل: ${faDigits(state.myPoints)}', style: Theme.of(context).textTheme.titleLarge)),
          ]),
        ),
        const SizedBox(height: 6),
        const Text('ثبت چالش‌ها بر اساس اعلام خود شماست و هر چالش در هر روز یک‌بار قابل ثبت است.', style: TextStyle(fontSize: 12)),
        const SectionTitle('چالش‌ها'),
        if (list.isEmpty) const AppCard(child: Text('در حال حاضر چالش فعالی وجود ندارد.')),
        for (final c in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(c.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
                  Chip(label: Text('${faDigits(c.points)} امتیاز'), visualDensity: VisualDensity.compact),
                ]),
                if (c.description.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(c.description)),
                Builder(builder: (context) {
                  final done = state.completedToday(c);
                  return FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                    onPressed: done
                        ? null
                        : () async {
                            try {
                              final p = await state.completeChallenge(c);
                              if (context.mounted) await CelebrationDialog.show(context, p);
                            } catch (e) {
                              if (context.mounted) showMsg(context, e.toString(), error: true);
                            }
                          },
                    icon: Icon(done ? Icons.check : Icons.task_alt),
                    label: Text(done ? 'امروز انجام شد' : 'انجام دادم'),
                  );
                }),
              ]),
            ),
          ),
        const SectionTitle('تاریخچه'),
        if (hist.isEmpty) const AppCard(child: Text('هنوز چالشی ثبت نکرده‌اید.')),
        for (final h in hist.take(30))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(children: [
                Expanded(child: Text(_title(h.challengeId))),
                Text(jalaliShort(parseKey(h.date)), style: const TextStyle(fontSize: 12)),
                const SizedBox(width: 10),
                Text('+${faDigits(h.points)}', style: const TextStyle(fontWeight: FontWeight.bold)),
              ]),
            ),
          ),
      ],
    );
  }

  String _title(String id) {
    for (final c in state.challenges) {
      if (c.id == id) return c.title;
    }
    return 'چالش حذف‌شده';
  }
}

// ----------------------------------------------------------------- Calculator
class CalculatorScreen extends StatefulWidget {
  final AppState state;
  const CalculatorScreen({super.key, required this.state});
  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  final _c = TextEditingController();
  BillResult? _r;
  String? _err;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _calc() {
    final v = parseNum(_c.text);
    if (v == null || v < 0) {
      setState(() {
        _err = 'یک مقدار معتبر برای مصرف وارد کنید.';
        _r = null;
      });
      return;
    }
    setState(() {
      _err = null;
      _r = widget.state.tariff.calculate(v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.state.tariff;
    return Scaffold(
      appBar: AppBar(title: const Text('ماشین‌حساب قبض')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (!t.isSet)
            AppCard(
              color: Theme.of(context).colorScheme.errorContainer,
              child: const Text('تعرفه برق هنوز ثبت نشده است، بنابراین محاسبه ممکن نیست. مدیر برنامه باید تعرفه رسمی را از بخش «تعرفه‌ها» در پنل مدیریت وارد کند.'),
            )
          else ...[
            TextField(
              controller: _c,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: 'مصرف ماهانه (کیلووات‌ساعت)', prefixIcon: const Icon(Icons.bolt), errorText: _err),
              onSubmitted: (_) => _calc(),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () {
                _c.text = widget.state.monthKwh.toStringAsFixed(1);
                _calc();
              },
              icon: const Icon(Icons.download),
              label: const Text('استفاده از مصرف ثبت‌شده این ماه'),
            ),
            const SizedBox(height: 10),
            FilledButton(onPressed: _calc, child: const Text('محاسبه')),
            if (_r != null) ...[
              const SectionTitle('جزئیات محاسبه'),
              AppCard(
                child: Column(children: [
                  for (final row in _r!.rows)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(children: [
                        Expanded(
                          flex: 3,
                          child: Text('${fmtNum(row.tier.from)} تا ${row.tier.to == null ? 'بالاتر' : fmtNum(row.tier.to!)}', style: const TextStyle(fontSize: 13)),
                        ),
                        Expanded(flex: 3, child: Text('${fmtNum(row.kwh, decimals: 1)} × ${fmtNum(row.tier.price, decimals: row.tier.price % 1 == 0 ? 0 : 2)}', style: const TextStyle(fontSize: 13))),
                        Expanded(flex: 3, child: Text(fmtNum(row.cost), textAlign: TextAlign.left, style: const TextStyle(fontWeight: FontWeight.bold))),
                      ]),
                    ),
                  const Divider(),
                  _line('جمع هزینه انرژی', fmtNum(_r!.energy)),
                  _line('مالیات/عوارض (${fmtNum(t.taxPercent, decimals: t.taxPercent % 1 == 0 ? 0 : 1)}٪)', fmtNum(_r!.tax)),
                  const Divider(),
                  _line('مبلغ کل (${t.unit})', fmtNum(_r!.total), bold: true),
                ]),
              ),
            ],
            const SizedBox(height: 12),
            Text('تعرفه ثبت‌شده توسط مدیر${t.source.isEmpty ? '' : ' (منبع: ${t.source})'}. مبلغ نهایی قبض ممکن است با سایر اقلام صورتحساب (مانند بدهی، عوارض ثابت و…) متفاوت باشد.', style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ),
    );
  }

  Widget _line(String a, String b, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(a, style: TextStyle(fontWeight: bold ? FontWeight.bold : null))),
          Text(b, style: TextStyle(fontWeight: bold ? FontWeight.bold : null, fontSize: bold ? 17 : null)),
        ]),
      );
}

// ---------------------------------------------------------------------- Guide
class GuideScreen extends StatelessWidget {
  final AppState state;
  const GuideScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final items = state.liveArticles;
    final cats = <String>[];
    for (final a in items) {
      if (!cats.contains(a.category)) cats.add(a.category);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('آموزش و راهنما')),
      body: items.isEmpty
          ? const Center(child: Text('محتوای آموزشی وجود ندارد.'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final cat in cats) ...[
                  SectionTitle(cat),
                  for (final a in items.where((x) => x.category == cat))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ExpansionTile(
                          shape: const Border(),
                          title: Text(a.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          expandedCrossAxisAlignment: CrossAxisAlignment.start,
                          children: [Text(a.body, style: const TextStyle(height: 1.8))],
                        ),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}

// --------------------------------------------------------------------- Alerts
class AlertsScreen extends StatefulWidget {
  final AppState state;
  const AlertsScreen({super.key, required this.state});
  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  late bool _en;
  late int _day;
  late TimeOfDay _time;

  @override
  void initState() {
    super.initState();
    final u = widget.state.current!;
    _en = u.reminderEnabled;
    _day = u.reminderDay;
    _time = TimeOfDay(hour: u.reminderHour, minute: u.reminderMinute);
  }

  Future<void> _save() async {
    final e = await widget.state.setReminder(_en, _day, _time.hour, _time.minute);
    if (!mounted) return;
    showMsg(context, e ?? (_en ? 'یادآوری فعال شد.' : 'یادآوری غیرفعال شد.'), error: e != null);
  }

  @override
  Widget build(BuildContext context) {
    final msgs = widget.state.alerts.where((a) => !a.deleted).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return Scaffold(
      appBar: AppBar(title: const Text('هشدارها')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('یادآوری پرداخت قبض'),
                subtitle: const Text('هر ماه شمسی در روز و ساعت انتخابی'),
                value: _en,
                onChanged: (v) => setState(() => _en = v),
              ),
              Row(children: [
                const Text('روز ماه:'),
                const SizedBox(width: 12),
                DropdownButton<int>(
                  value: _day,
                  items: [for (var d = 1; d <= 29; d++) DropdownMenuItem(value: d, child: Text(faDigits(d)))],
                  onChanged: (v) => setState(() => _day = v ?? _day),
                ),
                const Spacer(),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(120, 44)),
                  icon: const Icon(Icons.access_time),
                  label: Text('${faDigits(_time.hour.toString().padLeft(2, '0'))}:${faDigits(_time.minute.toString().padLeft(2, '0'))}'),
                  onPressed: () async {
                    final t = await showTimePicker(context: context, initialTime: _time);
                    if (t != null) setState(() => _time = t);
                  },
                ),
              ]),
              const SizedBox(height: 10),
              FilledButton(onPressed: _save, child: const Text('ذخیره تنظیمات')),
              const SizedBox(height: 6),
              const Text('اعلان‌ها برای ۱۲ ماه آینده زمان‌بندی می‌شوند و با هر بار باز کردن برنامه تمدید می‌شوند. بدون مجوز اعلان در اندروید، اعلانی نمایش داده نمی‌شود.', style: TextStyle(fontSize: 12)),
            ]),
          ),
          const SectionTitle('اعلان‌های مهم'),
          if (msgs.isEmpty) const AppCard(child: Text('اعلان جدیدی وجود ندارد.')),
          for (final a in msgs)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(a.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(a.body),
                  const SizedBox(height: 4),
                  Text(jalaliStr(DateTime.fromMillisecondsSinceEpoch(a.createdAt)), style: const TextStyle(fontSize: 11)),
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------------- Profile
class ProfilePage extends StatefulWidget {
  final AppState state;
  const ProfilePage({super.key, required this.state});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final TextEditingController _first;
  late final TextEditingController _last;
  late final TextEditingController _contact;

  @override
  void initState() {
    super.initState();
    final u = widget.state.current!;
    _first = TextEditingController(text: u.firstName);
    _last = TextEditingController(text: u.lastName);
    _contact = TextEditingController(text: u.contact);
  }

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _contact.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final e = await widget.state.updateProfile(_first.text, _last.text, _contact.text);
    if (mounted) showMsg(context, e ?? 'اطلاعات ذخیره شد.', error: e != null);
  }

  Future<void> _password() async {
    final o = TextEditingController();
    final n = TextEditingController();
    final n2 = TextEditingController();
    String? err;
    await showDialog<void>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setS) => AlertDialog(
          title: const Text('تغییر رمز عبور'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              PasswordField(controller: o, label: 'رمز فعلی'),
              const SizedBox(height: 10),
              PasswordField(controller: n, label: 'رمز جدید'),
              const SizedBox(height: 10),
              PasswordField(controller: n2, label: 'تکرار رمز جدید'),
              if (err != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(err!, style: TextStyle(color: Theme.of(c).colorScheme.error))),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('انصراف')),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(90, 44)),
              onPressed: () async {
                final e = await widget.state.changePassword(o.text, n.text, n2.text);
                if (e != null) {
                  setS(() => err = e);
                } else if (c.mounted) {
                  Navigator.pop(c);
                  if (mounted) showMsg(context, 'رمز عبور تغییر کرد.');
                }
              },
              child: const Text('ذخیره'),
            ),
          ],
        ),
      ),
    );
    o.dispose();
    n.dispose();
    n2.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('پنل کاربری', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 14),
        TextField(controller: _first, decoration: const InputDecoration(labelText: 'نام')),
        const SizedBox(height: 12),
        TextField(controller: _last, decoration: const InputDecoration(labelText: 'نام خانوادگی')),
        const SizedBox(height: 12),
        TextField(controller: _contact, decoration: const InputDecoration(labelText: 'ایمیل یا شماره موبایل')),
        const SizedBox(height: 12),
        FilledButton(onPressed: _save, child: const Text('ذخیره اطلاعات')),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: _password, icon: const Icon(Icons.key), label: const Text('تغییر رمز عبور')),
        const SectionTitle('ظاهر برنامه'),
        Wrap(
          spacing: 10,
          children: [
            for (final e in AppTheme.names.entries)
              ChoiceChip(
                label: Text(e.value),
                selected: s.themeId == e.key,
                onSelected: (_) => s.setTheme(e.key),
              ),
          ],
        ),
        const SectionTitle('همگام‌سازی'),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(s.online ? Icons.cloud_done_outlined : Icons.cloud_off, color: s.online ? cs.primary : cs.error),
              const SizedBox(width: 8),
              Text(s.online ? 'متصل به اینترنت' : 'آفلاین'),
            ]),
            const SizedBox(height: 6),
            Text('تغییرات در انتظار همگام‌سازی: ${faDigits(s.pendingChanges)}'),
            if (!s.syncConfigured)
              const Text('سرور/کلید API توسط مدیر تنظیم نشده است؛ داده‌ها فقط روی همین دستگاه ذخیره می‌شوند.', style: TextStyle(fontSize: 12)),
            if (s.lastSyncMessage != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(s.lastSyncMessage!, style: const TextStyle(fontSize: 12))),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: s.syncing
                  ? null
                  : () async {
                      final m = await s.syncNow();
                      if (context.mounted) showMsg(context, m);
                    },
              icon: s.syncing ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.sync),
              label: const Text('همگام‌سازی اکنون'),
            ),
          ]),
        ),
        const SizedBox(height: 18),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: cs.error),
          onPressed: () async {
            if (await confirmDialog(context, 'خروج', 'از حساب کاربری خارج می‌شوید؟')) {
              await s.logout();
            }
          },
          icon: const Icon(Icons.logout),
          label: const Text('خروج از حساب'),
        ),
      ],
    );
  }
}
