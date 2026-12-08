import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'backup.dart';
import 'screens/account_screen.dart';
import 'screens/albums_screen.dart';
import 'screens/backup_setup_screen.dart';
import 'screens/login_screen.dart';
import 'screens/files_screen.dart';
import 'screens/people_screen.dart';
import 'screens/photos_screen.dart';
import 'screens/splash_screen.dart';
import 'settings.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('nl');
  await Settings.init();
  runApp(const LeliCloudApp());
}

class LeliCloudApp extends StatelessWidget {
  const LeliCloudApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LeliCloud',
      debugShowCheckedModeBanner: false,
      theme: LC.theme(Brightness.light),
      darkTheme: LC.theme(Brightness.dark),
      locale: const Locale('nl'),
      supportedLocales: const [Locale('nl'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Eerst het opstartscherm, daarna inloggen / back-up instellen / de app
      home: SplashScreen(next: (_) => const Root()),
    );
  }
}

/// Bepaalt het startscherm: inloggen → back-up instellen (eerste keer) → de app.
class Root extends StatelessWidget {
  const Root({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Settings.loggedIn) return const LoginScreen();
    if (!Settings.setupDone) return const BackupSetupScreen(firstRun: true);
    return const HomeShell();
  }
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Backup.schedule();
    _autoBackup();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Elke keer dat de app weer geopend wordt: nieuwe foto's meteen back-uppen
    if (state == AppLifecycleState.resumed) _autoBackup();
  }

  Future<void> _autoBackup() async {
    if (Settings.mode == BackupMode.off) return;
    final r = await Backup.run();
    if (!mounted) return;
    if (r == 'Log opnieuw in') {
      await Settings.setToken(null);
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const Root()), (_) => false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _tab, children: const [
        PhotosScreen(),
        AlbumsScreen(),
        PeopleScreen(),
        FilesScreen(),
        AccountScreen(),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.photo_outlined), selectedIcon: Icon(Icons.photo), label: "Foto's"),
          NavigationDestination(icon: Icon(Icons.photo_library_outlined), selectedIcon: Icon(Icons.photo_library), label: 'Albums'),
          NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'Personen'),
          NavigationDestination(icon: Icon(Icons.folder_outlined), selectedIcon: Icon(Icons.folder), label: 'Bestanden'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Account'),
        ],
      ),
    );
  }
}
