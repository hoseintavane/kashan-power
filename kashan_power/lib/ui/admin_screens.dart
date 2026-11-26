import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/models.dart';
import '../core/util.dart';
import 'common.dart';

class FieldSpec {
  final String label;
  final String initial;
  final bool multiline;
  final bool number;
  const FieldSpec(this.label, {this.initial = '', this.multiline = false, this.number = false});
}

Future<void> formDialog(
  BuildContext context, {
  required String title,
  required List<FieldSpec> fields,
  String? switchLabel,
  bool switchInitial = true,
  required Future<String?> Function(List<String> values, bool sw) onSave,
}) async {
  final ctrls = fields.map((f) => TextEditingController(text: f.initial)).toList();
  var sw = switchInitial;
  String? err;
  await showDialog<void>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setS) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < fields.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  controller: ctrls[i],
                  minLines: fields[i].multiline ? 4 : 1,
                  maxLines: fields[i].multiline ? 10 : 1,
                  keyboardType: fields[i].number ? const TextInputType.numberWithOptions(decimal: true) : null,
                  decoration: InputDecoration(labelText: fields[i].label),
                ),
              ),
            if (switchLabel != null)
              SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(switchLabel), value: sw, onChanged: (v) => setS(() => sw = v)),
            if (err != null) Text(err!, style: TextStyle(color: Theme.of(c).colorScheme.error)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('انصراف')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(90, 44)),
            onPressed: () async {
              final e = await onSave(ctrls.map((x) => x.text).toList(), sw);
              if (e != null) {
                setS(() => err = e);
              } else if (c.mounted) {
                Navigator.pop(c);
              }
            },
            child: const Text('ذخیره'),
          ),
        ],
      ),
    ),
  );
  for (final c in ctrls) {
    c.dispose();
  }
}

class AdminPanel extends StatelessWidget {
  final AppState state;
  const AdminPanel({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    // Access separation: a non-admin can never see this panel.
    if (!state.isAdmin) {
      return const Scaffold(body: Center(child: Text('دسترسی مجاز نیست.')));
    }
    return DefaultTabController(
      length: 7,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('پنل مدیریت'),
          actions: [
            IconButton(
              tooltip: 'خروج',
              icon: const Icon(Icons.logout),
              onPressed: () async {
                if (await confirmDialog(context, 'خروج', 'از پنل مدیریت خارج می‌شوید؟')) {
                  await state.logout();
                }
              },
            ),
          ],
          bottom: const TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
            Tab(text: 'آمار'),
            Tab(text: 'کاربران'),
            Tab(text: 'چالش‌ها'),
            Tab(text: 'آموزش'),
            Tab(text: 'تعرفه‌ها'),
            Tab(text: 'هشدارها'),
            Tab(text: 'مدیریت API'),
          ]),
        ),
        body: TabBarView(children: [
          _StatsTab(state: state),
          _UsersTab(state: state),
          _ChallengesTab(state: state),
          _ArticlesTab(state: state),
          _TariffTab(state: state),
          _AlertsTab(state: state),
          _ApiTab(state: state),
        ]),
      ),
    );
  }
}

void _result(BuildContext context, String? e, [String ok = 'انجام شد.']) {
  showMsg(context, e ?? ok, error: e != null);
}

class _StatsTab extends StatelessWidget {
  final AppState state;
  const _StatsTab({required this.state});
  @override
  Widget build(BuildContext context) {
    final live = state.readings.where((r) => !r.deleted).toList();
    final totalKwh = live.fold<double>(0, (s, r) => s + r.kwh);
    final comps = state.completions.where((c) => !c.deleted).toList();
    final pts = comps.fold<int>(0, (s, c) => s + c.points);
    final cs = Theme.of(context).colorScheme;
    return ListView(padding: const EdgeInsets.all(16), children: [
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.3,
        children: [
          StatCard(icon: Icons.people, label: 'کاربران (غیر مدیر)', value: faDigits(state.users.where((u) => !u.isAdmin).length)),
          StatCard(icon: Icons.bolt, label: 'مجموع مصرف ثبت‌شده', value: '${fmtNum(totalKwh, decimals: 1)} kWh', color: cs.secondaryContainer),
          StatCard(icon: Icons.edit_note, label: 'تعداد ثبت‌های مصرف', value: faDigits(live.length), color: cs.tertiaryContainer),
          StatCard(icon: Icons.emoji_events, label: 'چالش‌های ثبت‌شده', value: faDigits(comps.length), sub: '${faDigits(pts)} امتیاز'),
        ],
      ),
      const SizedBox(height: 12),
      AppCard(child: Text('آمار فقط شامل داده‌های ذخیره‌شده روی همین دستگاه (و داده‌های همگام‌شده با سرور) است.', style: Theme.of(context).textTheme.bodySmall)),
    ]);
  }
}

class _UsersTab extends StatelessWidget {
  final AppState state;
  const _UsersTab({required this.state});
  @override
  Widget build(BuildContext context) {
    final list = [...state.users]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return ListView(padding: const EdgeInsets.all(16), children: [
      for (final u in list)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(u.fullName, style: const TextStyle(fontWeight: FontWeight.bold))),
                Chip(label: Text(u.isAdmin ? 'مدیر' : 'کاربر'), visualDensity: VisualDensity.compact),
              ]),
              Text(u.contact, textDirection: TextDirection.ltr),
              Text('امتیاز: ${faDigits(state.pointsOf(u.id))} · ثبت‌ها: ${faDigits(state.readings.where((r) => r.userId == u.id && !r.deleted).length)}', style: const TextStyle(fontSize: 12)),
              if (u.id != state.current?.id)
                Row(children: [
                  TextButton(
                    onPressed: () async => _result(context, await state.setUserRole(u, !u.isAdmin)),
                    child: Text(u.isAdmin ? 'تبدیل به کاربر' : 'ارتقا به مدیر'),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                    onPressed: () async {
                      if (await confirmDialog(context, 'حذف کاربر', 'کاربر و همه ثبت‌های او حذف می‌شود. ادامه می‌دهید؟')) {
                        if (context.mounted) _result(context, await state.deleteUser(u), 'کاربر حذف شد.');
                      }
                    },
                    child: const Text('حذف'),
                  ),
                ]),
            ]),
          ),
        ),
    ]);
  }
}

class _ChallengesTab extends StatelessWidget {
  final AppState state;
  const _ChallengesTab({required this.state});

  void _edit(BuildContext context, Challenge? c) {
    formDialog(
      context,
      title: c == null ? 'چالش جدید' : 'ویرایش چالش',
      fields: [
        FieldSpec('عنوان', initial: c?.title ?? ''),
        FieldSpec('توضیح', initial: c?.description ?? '', multiline: true),
        FieldSpec('امتیاز', initial: c == null ? '10' : faDigits(c.points), number: true),
      ],
      switchLabel: 'فعال',
      switchInitial: c?.active ?? true,
      onSave: (v, sw) async {
        final p = parseNum(v[2]);
        if (p == null || p != p.roundToDouble()) return 'امتیاز باید عدد صحیح باشد.';
        return state.saveChallenge(c, v[0], v[1], p.toInt(), sw);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = state.challenges.where((c) => !c.deleted).toList();
    return Scaffold(
      floatingActionButton: FloatingActionButton(onPressed: () => _edit(context, null), child: const Icon(Icons.add)),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 90), children: [
        if (list.isEmpty) const AppCard(child: Text('چالشی وجود ندارد.')),
        for (final c in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text('${faDigits(c.points)} امتیاز · ${c.active ? 'فعال' : 'غیرفعال'}', style: const TextStyle(fontSize: 12)),
                  ]),
                ),
                IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(context, c)),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirmDialog(context, 'حذف چالش', 'این چالش حذف شود؟ امتیازهای قبلی کاربران حفظ می‌شود.')) {
                      if (context.mounted) _result(context, await state.deleteChallenge(c), 'حذف شد.');
                    }
                  },
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}

class _ArticlesTab extends StatelessWidget {
  final AppState state;
  const _ArticlesTab({required this.state});

  void _edit(BuildContext context, Article? a) {
    formDialog(
      context,
      title: a == null ? 'مطلب جدید' : 'ویرایش مطلب',
      fields: [
        FieldSpec('عنوان', initial: a?.title ?? ''),
        FieldSpec('دسته‌بندی', initial: a?.category ?? ''),
        FieldSpec('متن', initial: a?.body ?? '', multiline: true),
      ],
      onSave: (v, _) => state.saveArticle(a, v[0], v[1], v[2]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = state.liveArticles;
    return Scaffold(
      floatingActionButton: FloatingActionButton(onPressed: () => _edit(context, null), child: const Icon(Icons.add)),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 90), children: [
        if (list.isEmpty) const AppCard(child: Text('محتوایی وجود ندارد.')),
        for (final a in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(a.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text(a.category, style: const TextStyle(fontSize: 12)),
                  ]),
                ),
                IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(context, a)),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirmDialog(context, 'حذف مطلب', 'این مطلب حذف شود؟')) {
                      if (context.mounted) _result(context, await state.deleteArticle(a), 'حذف شد.');
                    }
                  },
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}

class _AlertsTab extends StatelessWidget {
  final AppState state;
  const _AlertsTab({required this.state});

  void _edit(BuildContext context, AlertMsg? a) {
    formDialog(
      context,
      title: a == null ? 'هشدار جدید' : 'ویرایش هشدار',
      fields: [
        FieldSpec('عنوان', initial: a?.title ?? ''),
        FieldSpec('متن', initial: a?.body ?? '', multiline: true),
      ],
      onSave: (v, _) => state.saveAlert(a, v[0], v[1]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = state.alerts.where((a) => !a.deleted).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return Scaffold(
      floatingActionButton: FloatingActionButton(onPressed: () => _edit(context, null), child: const Icon(Icons.add)),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 90), children: [
        const AppCard(child: Text('هشدارهای ثبت‌شده در بخش هشدارها و داشبورد همه کاربران نمایش داده می‌شود.')),
        const SizedBox(height: 8),
        for (final a in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(a.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text(a.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ]),
                ),
                IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(context, a)),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirmDialog(context, 'حذف هشدار', 'این هشدار حذف شود؟')) {
                      if (context.mounted) _result(context, await state.deleteAlert(a), 'حذف شد.');
                    }
                  },
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}

class _TariffTab extends StatefulWidget {
  final AppState state;
  const _TariffTab({required this.state});
  @override
  State<_TariffTab> createState() => _TariffTabState();
}

class _Row {
  final TextEditingController to;
  final TextEditingController price;
  _Row(String t, String p)
      : to = TextEditingController(text: t),
        price = TextEditingController(text: p);
  void dispose() {
    to.dispose();
    price.dispose();
  }
}

class _TariffTabState extends State<_TariffTab> {
  final List<_Row> _rows = [];
  late final TextEditingController _tax;
  late final TextEditingController _unit;
  late final TextEditingController _source;

  String _n(double v) => v % 1 == 0 ? v.toInt().toString() : v.toString();

  @override
  void initState() {
    super.initState();
    final t = widget.state.tariff;
    for (final tier in t.tiers) {
      _rows.add(_Row(tier.to == null ? '' : _n(tier.to!), _n(tier.price)));
    }
    if (_rows.isEmpty) _rows.add(_Row('', ''));
    _tax = TextEditingController(text: _n(t.taxPercent));
    _unit = TextEditingController(text: t.unit);
    _source = TextEditingController(text: t.source);
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    _tax.dispose();
    _unit.dispose();
    _source.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final tiers = <TariffTier>[];
    var from = 0.0;
    for (var i = 0; i < _rows.length; i++) {
      final r = _rows[i];
      final price = parseNum(r.price.text);
      if (price == null) {
        showMsg(context, 'قیمت پله ${faDigits(i + 1)} نامعتبر است.', error: true);
        return;
      }
      double? to;
      if (r.to.text.trim().isNotEmpty) {
        to = parseNum(r.to.text);
        if (to == null) {
          showMsg(context, 'سقف پله ${faDigits(i + 1)} نامعتبر است.', error: true);
          return;
        }
      }
      tiers.add(TariffTier(from: from, to: to, price: price));
      if (to == null) break;
      from = to;
    }
    final tax = parseNum(_tax.text) ?? 0;
    final e = await widget.state.saveTariff(tiers, tax, _source.text, _unit.text);
    if (mounted) _result(context, e, 'تعرفه ذخیره شد.');
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      AppCard(
        color: Theme.of(context).colorScheme.tertiaryContainer,
        child: const Text('تعرفه‌ها را از منبع رسمی (شرکت توزیع نیروی برق/توانیر) وارد کنید. برنامه هیچ تعرفه‌ای را به‌صورت پیش‌فرض فرض نمی‌کند تا مبلغ نادرست نشان داده نشود.'),
      ),
      const SectionTitle('پله‌های مصرف'),
      for (var i = 0; i < _rows.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            Text('${faDigits(i + 1)}.'),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _rows[i].to,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'سقف پله (kWh) – خالی = بدون سقف', isDense: true),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _rows[i].price,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'قیمت هر kWh', isDense: true),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: _rows.length > 1
                  ? () => setState(() {
                        _rows.removeAt(i);
                      })
                  : null,
            ),
          ]),
        ),
      OutlinedButton.icon(
        onPressed: () => setState(() => _rows.add(_Row('', ''))),
        icon: const Icon(Icons.add),
        label: const Text('افزودن پله'),
      ),
      const SectionTitle('سایر'),
      TextField(controller: _tax, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'مالیات/عوارض (درصد)')),
      const SizedBox(height: 10),
      TextField(controller: _unit, decoration: const InputDecoration(labelText: 'واحد پول (مثلاً تومان)')),
      const SizedBox(height: 10),
      TextField(controller: _source, decoration: const InputDecoration(labelText: 'منبع/تاریخ تعرفه (برای نمایش به کاربران)')),
      const SizedBox(height: 16),
      FilledButton(onPressed: _save, child: const Text('ذخیره تعرفه')),
    ]);
  }
}

class _ApiTab extends StatefulWidget {
  final AppState state;
  const _ApiTab({required this.state});
  @override
  State<_ApiTab> createState() => _ApiTabState();
}

class _ApiTabState extends State<_ApiTab> {
  late final TextEditingController _base;

  @override
  void initState() {
    super.initState();
    _base = TextEditingController(text: widget.state.apiBase);
  }

  @override
  void dispose() {
    _base.dispose();
    super.dispose();
  }

  void _edit(ApiKey? k) {
    formDialog(
      context,
      title: k == null ? 'کلید API جدید' : 'ویرایش کلید',
      fields: [
        FieldSpec('نام (مثلاً سرور اصلی)', initial: k?.name ?? ''),
        FieldSpec('مقدار کلید', initial: k?.value ?? ''),
      ],
      onSave: (v, _) => widget.state.saveApiKey(k, v[0], v[1]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state;
    return Scaffold(
      floatingActionButton: FloatingActionButton(onPressed: () => _edit(null), child: const Icon(Icons.add)),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 90), children: [
        const AppCard(child: Text('کلیدها در حافظه امن دستگاه (Keystore اندروید) نگهداری می‌شوند و فقط به‌صورت پوشیده نمایش داده می‌شوند. از کلید فعال برای همگام‌سازی با سرور استفاده می‌شود. این برنامه سرور ندارد؛ آدرس سرور خودتان را (فقط https) وارد کنید.')),
        const SectionTitle('آدرس سرور همگام‌سازی'),
        TextField(
          controller: _base,
          keyboardType: TextInputType.url,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(labelText: 'https://example.com/api'),
        ),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: () async => _result(context, await s.saveApiBase(_base.text), 'آدرس ذخیره شد.'),
          child: const Text('ذخیره آدرس'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () async {
            final m = await s.syncNow();
            if (context.mounted) showMsg(context, m);
          },
          icon: const Icon(Icons.sync),
          label: const Text('آزمایش همگام‌سازی'),
        ),
        if (!s.secureStorageOk)
          const Padding(padding: EdgeInsets.only(top: 8), child: Text('هشدار: ذخیره امن در دستگاه در دسترس نیست.')),
        const SectionTitle('کلیدهای API'),
        if (s.apiKeys.isEmpty) const AppCard(child: Text('هنوز کلیدی ثبت نشده است.')),
        for (final k in s.apiKeys)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(k.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    Text(k.masked, textDirection: TextDirection.ltr),
                  ]),
                ),
                if (k.active)
                  const Chip(label: Text('فعال'), visualDensity: VisualDensity.compact)
                else
                  TextButton(onPressed: () async => _result(context, await s.activateApiKey(k), 'کلید فعال شد.'), child: const Text('فعال‌سازی')),
                IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(k)),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    if (await confirmDialog(context, 'حذف کلید', 'این کلید حذف شود؟')) {
                      if (context.mounted) _result(context, await s.deleteApiKey(k), 'حذف شد.');
                    }
                  },
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}
