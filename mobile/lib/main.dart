import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'api/api_client.dart';
import 'config.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'state/auth_state.dart';
import 'state/reports_state.dart';
import 'theme/app_theme.dart';
import 'widgets/chunky.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Color(0x00000000),
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFF0D0D0F),
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  runApp(const CarCheckApp());
}

class CarCheckApp extends StatefulWidget {
  const CarCheckApp({super.key});

  @override
  State<CarCheckApp> createState() => _CarCheckAppState();
}

class _CarCheckAppState extends State<CarCheckApp> {
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();
  late final ApiClient _api;
  late final AuthState _auth;
  late final ReportsState _reports;

  @override
  void initState() {
    super.initState();
    _api = ApiClient(baseUrl: kApiBase);
    _auth = AuthState(_api);
    _reports = ReportsState(_api);
    _auth.onLoggedOut = () {
      _navKey.currentState?.popUntil((route) => route.isFirst);
      _reports.clear();
    };
    _auth.init();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: _api),
        ChangeNotifierProvider<AuthState>.value(value: _auth),
        ChangeNotifierProvider<ReportsState>.value(value: _reports),
      ],
      child: MaterialApp(
        navigatorKey: _navKey,
        title: 'CarCheck PK',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.light),
        darkTheme: AppTheme.build(Brightness.dark),
        themeMode: ThemeMode.dark,
        home: const _Gate(),
      ),
    );
  }
}

/// Splash while we check the saved session, then Login or Home.
class _Gate extends StatelessWidget {
  const _Gate();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthState>();
    if (!auth.ready) {
      final p = Pal.of(context);
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const BrandMark(size: 28),
              const SizedBox(height: 28),
              CircularProgressIndicator(color: p.text),
            ],
          ),
        ),
      );
    }
    return auth.loggedIn ? const HomeShell() : const LoginScreen();
  }
}
