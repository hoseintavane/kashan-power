import 'package:flutter/material.dart';

import '../core/app_state.dart';
import 'common.dart';

class WelcomeScreen extends StatelessWidget {
  final AppState state;
  const WelcomeScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [cs.primaryContainer, cs.surface],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Spacer(),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.6, end: 1),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.elasticOut,
                  builder: (c, v, child) => Transform.scale(scale: v, child: child),
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle),
                    child: Icon(Icons.bolt, size: 72, color: cs.onPrimary),
                  ),
                ),
                const SizedBox(height: 28),
                Text('مدیریت هوشمند مصرف برق',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text('کاشان', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                Text(
                  'مصرف برق خود را ثبت کنید، نمودارها را ببینید، هزینه قبض را محاسبه کنید و با چالش‌ها صرفه‌جویی کنید.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => LoginScreen(state: state))),
                  child: const Text('ورود'),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => RegisterScreen(state: state))),
                  child: const Text('ثبت‌نام'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => AdminLoginScreen(state: state))),
                  child: const Text('ورود مدیر'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  final AppState state;
  const LoginScreen({super.key, required this.state});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _contact = TextEditingController();
  final _pass = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _contact.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final e = await widget.state.login(_contact.text, _pass.text, adminLogin: false);
    if (!mounted) return;
    if (e != null) {
      setState(() {
        _error = e;
        _busy = false;
      });
    } else {
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ورود')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          TextField(
            controller: _contact,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'ایمیل یا شماره موبایل', prefixIcon: Icon(Icons.person_outline)),
          ),
          const SizedBox(height: 14),
          PasswordField(controller: _pass, label: 'رمز عبور'),
          if (_error != null) _ErrorBox(_error!),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : const Text('ورود'),
          ),
          TextButton(
            onPressed: () => Navigator.pushReplacement(
                context, MaterialPageRoute(builder: (_) => RegisterScreen(state: widget.state))),
            child: const Text('حساب ندارید؟ ثبت‌نام'),
          ),
        ],
      ),
    );
  }
}

class RegisterScreen extends StatefulWidget {
  final AppState state;
  const RegisterScreen({super.key, required this.state});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _contact = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_first, _last, _contact, _pass, _pass2]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final e = await widget.state
        .register(_first.text, _last.text, _contact.text, _pass.text, _pass2.text);
    if (!mounted) return;
    if (e != null) {
      setState(() {
        _error = e;
        _busy = false;
      });
    } else {
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ثبت‌نام')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          TextField(controller: _first, decoration: const InputDecoration(labelText: 'نام', prefixIcon: Icon(Icons.badge_outlined))),
          const SizedBox(height: 14),
          TextField(controller: _last, decoration: const InputDecoration(labelText: 'نام خانوادگی', prefixIcon: Icon(Icons.badge_outlined))),
          const SizedBox(height: 14),
          TextField(
            controller: _contact,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'ایمیل یا شماره موبایل', prefixIcon: Icon(Icons.alternate_email)),
          ),
          const SizedBox(height: 14),
          PasswordField(controller: _pass, label: 'رمز عبور (حداقل ۶ کاراکتر)'),
          const SizedBox(height: 14),
          PasswordField(controller: _pass2, label: 'تکرار رمز عبور'),
          if (_error != null) _ErrorBox(_error!),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : const Text('ایجاد حساب'),
          ),
        ],
      ),
    );
  }
}

/// Admin entry. If no admin exists on this device yet, the first launch lets
/// the person create one (there is no default/hard-coded admin password).
class AdminLoginScreen extends StatefulWidget {
  final AppState state;
  const AdminLoginScreen({super.key, required this.state});
  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _contact = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_first, _last, _contact, _pass, _pass2]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit(bool setup) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final e = setup
        ? await widget.state.createFirstAdmin(_first.text, _last.text, _contact.text, _pass.text, _pass2.text)
        : await widget.state.login(_contact.text, _pass.text, adminLogin: true);
    if (!mounted) return;
    if (e != null) {
      setState(() {
        _error = e;
        _busy = false;
      });
    } else {
      Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final setup = !widget.state.hasAdmin;
    return Scaffold(
      appBar: AppBar(title: Text(setup ? 'ایجاد مدیر' : 'ورود مدیر')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          if (setup) ...[
            const AppCard(
              child: Text('هنوز مدیری روی این دستگاه ایجاد نشده است. اولین حساب مدیر را با رمز دلخواه خود بسازید. این کار فقط یک‌بار ممکن است.'),
            ),
            const SizedBox(height: 14),
            TextField(controller: _first, decoration: const InputDecoration(labelText: 'نام', prefixIcon: Icon(Icons.badge_outlined))),
            const SizedBox(height: 14),
            TextField(controller: _last, decoration: const InputDecoration(labelText: 'نام خانوادگی', prefixIcon: Icon(Icons.badge_outlined))),
            const SizedBox(height: 14),
          ],
          TextField(
            controller: _contact,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'ایمیل یا شماره موبایل', prefixIcon: Icon(Icons.admin_panel_settings_outlined)),
          ),
          const SizedBox(height: 14),
          PasswordField(controller: _pass, label: 'رمز عبور'),
          if (setup) ...[
            const SizedBox(height: 14),
            PasswordField(controller: _pass2, label: 'تکرار رمز عبور'),
          ],
          if (_error != null) _ErrorBox(_error!),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: _busy ? null : () => _submit(setup),
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : Text(setup ? 'ایجاد حساب مدیر' : 'ورود'),
          ),
        ],
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  final String text;
  const _ErrorBox(this.text);
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: cs.errorContainer, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Icon(Icons.error_outline, color: cs.onErrorContainer),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(color: cs.onErrorContainer))),
        ]),
      ),
    );
  }
}
