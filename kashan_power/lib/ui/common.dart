import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/util.dart';

class AppTheme {
  static const names = {
    'green': 'سبز',
    'blue': 'آبی',
    'orange': 'نارنجی',
    'dark': 'تیره',
  };

  static ThemeData of(String id) {
    switch (id) {
      case 'blue':
        return _build(Colors.blue, Brightness.light);
      case 'orange':
        return _build(Colors.deepOrange, Brightness.light);
      case 'dark':
        return _build(Colors.teal, Brightness.dark);
      case 'green':
      default:
        return _build(Colors.green, Brightness.light);
    }
  }

  static ThemeData _build(Color seed, Brightness b) {
    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: b);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      cardTheme: CardThemeData(
        elevation: 0,
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        filled: true,
        fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      appBarTheme: const AppBarTheme(centerTitle: true),
    );
  }
}

void showMsg(BuildContext context, String msg, {bool error = false}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    content: Text(msg),
    behavior: SnackBarBehavior.floating,
    backgroundColor: error ? Theme.of(context).colorScheme.error : null,
  ));
}

Future<bool> confirmDialog(BuildContext context, String title, String body) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('انصراف')),
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          style: FilledButton.styleFrom(minimumSize: const Size(90, 44)),
          child: const Text('تأیید'),
        ),
      ],
    ),
  );
  return r == true;
}

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final VoidCallback? onTap;
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      color: color,
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
      );
}

class PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  const PasswordField({super.key, required this.controller, required this.label});
  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hide = true;
  @override
  Widget build(BuildContext context) => TextField(
        controller: widget.controller,
        obscureText: _hide,
        decoration: InputDecoration(
          labelText: widget.label,
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: IconButton(
            icon: Icon(_hide ? Icons.visibility_off : Icons.visibility),
            onPressed: () => setState(() => _hide = !_hide),
          ),
        ),
      );
}

class StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? sub;
  final Color? color;
  const StatCard({super.key, required this.icon, required this.label, required this.value, this.sub, this.color});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = color ?? cs.primaryContainer;
    return AppCard(
      color: c,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: cs.onPrimaryContainer),
          const SizedBox(height: 10),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
          ),
          if (sub != null) Text(sub!, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// Animated bar chart drawn with CustomPainter (no external chart library).
class BarChart extends StatelessWidget {
  final List<Bucket> data;
  const BarChart({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      height: 230,
      width: double.infinity,
      child: TweenAnimationBuilder<double>(
        key: ValueKey(data.map((e) => e.value).join(',')),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (c, t, _) => CustomPaint(
          painter: _BarPainter(data, t, cs.primary, cs.onSurface, cs.outlineVariant),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  final List<Bucket> data;
  final double t;
  final Color bar;
  final Color text;
  final Color line;
  _BarPainter(this.data, this.t, this.bar, this.text, this.line);

  void _label(Canvas c, String s, Offset center, double size, {FontWeight w = FontWeight.normal}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(color: text, fontSize: size, fontWeight: w)),
      textDirection: TextDirection.rtl,
    )..layout(maxWidth: 80);
    tp.paint(c, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;
    const top = 24.0;
    const bottom = 34.0;
    final h = size.height - top - bottom;
    var maxV = data.map((e) => e.value).fold<double>(0, math.max);
    if (maxV <= 0) maxV = 1;
    final slot = size.width / data.length;
    final barW = slot * 0.55;
    final base = Paint()
      ..color = line
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, top + h), Offset(size.width, top + h), base);
    final n = data.length;
    for (var i = 0; i < n; i++) {
      // oldest on the right (RTL reading order)
      final x = size.width - slot * (i + 0.5);
      final b = data[i];
      final bh = (b.value / maxV) * h * t;
      final r = RRect.fromRectAndCorners(
        Rect.fromLTWH(x - barW / 2, top + h - bh, barW, bh),
        topLeft: const Radius.circular(8),
        topRight: const Radius.circular(8),
      );
      final isLast = i == n - 1;
      canvas.drawRRect(r, Paint()..color = isLast ? bar : bar.withValues(alpha: 0.55));
      if (b.value > 0) {
        _label(canvas, fmtNum(b.value, decimals: b.value >= 100 ? 0 : 1), Offset(x, top + h - bh - 10), 10,
            w: FontWeight.bold);
      }
      _label(canvas, b.label, Offset(x, top + h + 16), 9);
    }
  }

  @override
  bool shouldRepaint(covariant _BarPainter o) => o.t != t || o.data != data || o.bar != bar;
}

/// Celebration dialog shown when points are earned.
class CelebrationDialog extends StatefulWidget {
  final int points;
  const CelebrationDialog({super.key, required this.points});

  static Future<void> show(BuildContext context, int points) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => CelebrationDialog(points: points),
    );
  }

  @override
  State<CelebrationDialog> createState() => _CelebrationDialogState();
}

class _CelebrationDialogState extends State<CelebrationDialog> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..forward();
    Future.delayed(const Duration(milliseconds: 2400), () {
      if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final scale = Curves.elasticOut.transform(_c.value.clamp(0.0, 1.0));
          return SizedBox(
            height: 280,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(size: const Size(300, 280), painter: _ConfettiPainter(_c.value, cs)),
                Transform.scale(
                  scale: scale,
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(28)),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.emoji_events, size: 72, color: Colors.amber.shade700),
                        const SizedBox(height: 8),
                        Text('آفرین!', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text('${faDigits(widget.points)} امتیاز گرفتید', style: Theme.of(context).textTheme.titleMedium),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  final double t;
  final ColorScheme cs;
  _ConfettiPainter(this.t, this.cs);

  @override
  void paint(Canvas canvas, Size size) {
    final colors = [cs.primary, cs.tertiary, Colors.amber, cs.secondary, Colors.pinkAccent];
    final center = Offset(size.width / 2, size.height / 2);
    for (var i = 0; i < 28; i++) {
      final ang = (i / 28) * math.pi * 2;
      final dist = 40 + 110 * Curves.easeOut.transform(t) * (0.6 + (i % 5) * 0.1);
      final p = center + Offset(math.cos(ang) * dist, math.sin(ang) * dist);
      canvas.drawCircle(p, 4 + (i % 3).toDouble(),
          Paint()..color = colors[i % colors.length].withValues(alpha: (1 - t * 0.7).clamp(0.0, 1.0)));
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter o) => o.t != t;
}

/// Dialog for entering a daily reading. Returns true if saved.
Future<bool> showAddReading(BuildContext context, AppState state) async {
  final ctrl = TextEditingController();
  var date = dayOnly(DateTime.now());
  String? err;
  final saved = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setS) => AlertDialog(
        title: const Text('ثبت مصرف روزانه'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: ctrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'مصرف (کیلووات‌ساعت)', prefixIcon: Icon(Icons.bolt)),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              icon: const Icon(Icons.event),
              label: Text(jalaliStr(date)),
              onPressed: () async {
                final p = await showDatePicker(
                  context: c,
                  initialDate: date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                  helpText: 'انتخاب تاریخ (میلادی)',
                );
                if (p != null) setS(() => date = dayOnly(p));
              },
            ),
            const SizedBox(height: 6),
            const Text('اگر برای این روز قبلاً مصرف ثبت کرده باشید، مقدار جدید جایگزین می‌شود.',
                style: TextStyle(fontSize: 12)),
            if (err != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(err!, style: TextStyle(color: Theme.of(c).colorScheme.error)),
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('انصراف')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(90, 44)),
            onPressed: () async {
              final v = parseNum(ctrl.text);
              if (v == null) {
                setS(() => err = 'یک عدد معتبر وارد کنید.');
                return;
              }
              final e = await state.addReading(date, v);
              if (e != null) {
                setS(() => err = e);
              } else if (c.mounted) {
                Navigator.pop(c, true);
              }
            },
            child: const Text('ذخیره'),
          ),
        ],
      ),
    ),
  );
  ctrl.dispose();
  return saved == true;
}
