import 'package:material_ui/material_ui.dart';

import 'core/api.dart';
import 'core/auth_store.dart';
import 'core/profile_store.dart';
import 'features/auth/login_screen.dart';
import 'features/explore/explore_screen.dart';
import 'features/home/home_screen.dart';
import 'features/map/map_screen.dart';
import 'features/profile/profile_screen.dart';
import 'theme/app_colors.dart';

class UniNavApp extends StatelessWidget {
  const UniNavApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'UniNav',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: canvas,
        colorScheme: ColorScheme.fromSeed(seedColor: blue, primary: blue),
        appBarTheme: const AppBarTheme(
          backgroundColor: canvas,
          elevation: 0,
          foregroundColor: ink,
        ),
      ),
      builder: (context, child) => AnimatedBuilder(
        animation: ProfileStore.instance,
        child: child,
        builder: (context, child) {
          if (child == null) return const SizedBox.shrink();
          final mediaQuery = MediaQuery.of(context);
          return MediaQuery(
            data: mediaQuery.copyWith(
              textScaler: TextScaler.linear(
                ProfileStore.instance.largeText ? 1.15 : 1,
              ),
            ),
            child: child,
          );
        },
      ),
      home: const AppEntryPoint(),
    );
  }
}

class AppEntryPoint extends StatefulWidget {
  const AppEntryPoint({super.key});

  @override
  State<AppEntryPoint> createState() => _AppEntryPointState();
}

class _AppEntryPointState extends State<AppEntryPoint> {
  AuthUser? _user;
  bool _checkingSession = true;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    var tokenWasRead = false;
    try {
      final token = await AuthStore.instance.readAccessToken();
      tokenWasRead = true;
      if (token == null) return;

      final user = AuthUser.fromJson(await Api.get('/api/auth/me'));
      await ProfileStore.instance.loadForUser(user.id);
      if (mounted) setState(() => _user = user);
    } on ApiException catch (error) {
      if (tokenWasRead && error.statusCode == 401) {
        await AuthStore.instance.clearAccessToken();
        if (mounted) _notice = 'Your session expired. Please sign in again.';
      } else if (mounted) {
        _notice = 'Could not validate your saved session: $error';
      }
    } catch (error) {
      if (mounted) {
        _notice = tokenWasRead
            ? 'Could not restore your account session: $error'
            : 'Secure session storage is unavailable: $error';
      }
    } finally {
      if (mounted) setState(() => _checkingSession = false);
    }
  }

  Future<void> _handleAuthenticated(AuthUser user) async {
    await ProfileStore.instance.loadForUser(user.id);
    if (!mounted) return;
    setState(() {
      _user = user;
      _notice = null;
    });
  }

  Future<void> _signOut() async {
    String? signOutWarning;
    try {
      await Api.post('/api/auth/logout', const {});
    } catch (error) {
      signOutWarning =
          'Signed out on this device, but server session revocation failed: '
          '$error';
    }
    await AuthStore.instance.clearAccessToken();
    if (!mounted) return;
    setState(() {
      _user = null;
      _notice = signOutWarning;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingSession) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_user == null) {
      return LoginScreen(
        notice: _notice,
        onAuthenticated: _handleAuthenticated,
      );
    }
    return MainShell(user: _user!, onSignOut: _signOut);
  }
}

class MainShell extends StatefulWidget {
  final AuthUser user;
  final Future<void> Function() onSignOut;

  const MainShell({super.key, required this.user, required this.onSignOut});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int tab = 0;
  late final List<Widget> pages = [
    HomeScreen(userName: widget.user.name),
    const ExploreScreen(),
    const MapScreen(),
    ProfileScreen(user: widget.user, onSignOut: widget.onSignOut),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Material(
        color: canvas,
        child: SafeArea(
          child: IndexedStack(index: tab, children: pages),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (value) => setState(() => tab = value),
        backgroundColor: Colors.white,
        indicatorColor: paleBlue,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.search_rounded),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map_rounded),
            label: 'Map',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
