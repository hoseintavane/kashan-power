import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/app_state.dart';
import 'core/services.dart';
import 'ui/admin_screens.dart';
import 'ui/auth_screens.dart';
import 'ui/common.dart';
import 'ui/main_screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (d) {
    FlutterError.presentError(d);
    debugPrint('FlutterError: ${d.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (e, st) {
    debugPrint('Uncaught: $e');
    return true;
  };

  final store = Store();
  final notifier = NotificationService();
  AppState? state;
  Object? fatal;
  try {
    await store.init();
    await notifier.init();
    state = AppState(store, notifier);
    await state.load();
  } catch (e, st) {
    debugPrint('Startup failed: $e\n$st');
    fatal = e;
  }
  runApp(fatal != null || state == null
      ? const _FatalApp()
      : KashanApp(state: state));
}

class _FatalApp extends StatelessWidget {
  const _FatalApp();
  @override
  Widget build(BuildContext context) => const MaterialApp(
        locale: Locale('fa', 'IR'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('راه‌اندازی برنامه با خطا مواجه شد. برنامه را ببندید و دوباره باز کنید.', textAlign: TextAlign.center),
              ),
            ),
          ),
        ),
      );
}

class KashanApp extends StatefulWidget {
  final AppState state;
  const KashanApp({super.key, required this.state});
  @override
  State<KashanApp> createState() => _KashanAppState();
}

class _KashanAppState extends State<KashanApp> {
  StreamSubscription<List<ConnectivityResult>>? _sub;

  @override
  void initState() {
    super.initState();
    _initConnectivity();
  }

  Future<void> _initConnectivity() async {
    try {
      final c = Connectivity();
      final first = await c.checkConnectivity();
      widget.state.setOnline(!first.contains(ConnectivityResult.none));
      _sub = c.onConnectivityChanged.listen((r) {
        widget.state.setOnline(!r.contains(ConnectivityResult.none));
      });
    } catch (e) {
      debugPrint('connectivity unavailable: $e');
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        final s = widget.state;
        final Widget home;
        if (s.current == null) {
          home = WelcomeScreen(state: s);
        } else if (s.isAdmin) {
          home = AdminPanel(state: s);
        } else {
          home = HomeShell(state: s);
        }
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'مدیریت برق کاشان',
          theme: AppTheme.of(s.themeId),
          locale: const Locale('fa', 'IR'),
          supportedLocales: const [Locale('fa', 'IR')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: home,
        );
      },
    );
  }
}
