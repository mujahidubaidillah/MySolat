import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'models/doa_item.dart';
import 'providers/app_state_provider.dart';
import 'screens/azan_settings_screen.dart';
import 'screens/doa_screen.dart';
import 'screens/hijri_calendar_screen.dart';
import 'screens/home_prayer_screen.dart';
import 'screens/qibla_compass_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NoorSolatApp());
}

class NoorSolatApp extends StatelessWidget {
  final AppStateProvider? overrideProvider;

  const NoorSolatApp({super.key, this.overrideProvider});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppStateProvider>(
      create: (_) {
        if (overrideProvider != null) return overrideProvider!;
        final provider = AppStateProvider();
        provider.initialize();
        return provider;
      },
      child: MaterialApp(
        title: 'MySolat',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme(),
        home: const MainShellScreen(),
      ),
    );
  }
}

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen>
    with WidgetsBindingObserver {
  int _selectedIndex = 0;
  DoaCategory? _doaInitialCategory;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Setiap kali pengguna membuka semula aplikasi dari latar belakang,
  /// semak sama ada tarikh hari ini perlukan sync JAKIM baharu.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final appState = context.read<AppStateProvider>();
      appState.syncJakimDailyIfNeeded(force: false);
      appState.refreshDeviceAudioState();
    }
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomePrayerScreen(
        onOpenFastingDuas: () {
          setState(() {
            _doaInitialCategory = DoaCategory.puasa;
            _selectedIndex = 2;
          });
        },
        onOpenAllDuas: () {
          setState(() {
            _doaInitialCategory = null;
            _selectedIndex = 2;
          });
        },
        onOpenSettings: () {
          setState(() {
            _selectedIndex = 4;
          });
        },
      ),
      const QiblaCompassScreen(),
      DoaScreen(initialCategory: _doaInitialCategory),
      const HijriCalendarScreen(),
      const AzanSettingsScreen(),
    ];

    final isWideScreen = MediaQuery.sizeOf(context).width >= 800;

    if (isWideScreen) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _selectedIndex,
              labelType: NavigationRailLabelType.all,
              onDestinationSelected: (index) {
                setState(() {
                  _selectedIndex = index;
                });
              },
              destinations: const [
                NavigationRailDestination(
                  icon: Icon(Icons.access_time_outlined),
                  selectedIcon: Icon(Icons.access_time_filled_rounded),
                  label: Text('Solat'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.explore_outlined),
                  selectedIcon: Icon(Icons.explore_rounded),
                  label: Text('Kiblat'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.menu_book_outlined),
                  selectedIcon: Icon(Icons.menu_book_rounded),
                  label: Text('Doa'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.calendar_month_outlined),
                  selectedIcon: Icon(Icons.calendar_month_rounded),
                  label: Text('Takwim'),
                ),
                NavigationRailDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings_rounded),
                  label: Text('Tetapan'),
                ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: IndexedStack(
                index: _selectedIndex,
                children: screens,
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.access_time_outlined),
            selectedIcon: Icon(Icons.access_time_filled_rounded),
            label: 'Solat',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded),
            label: 'Kiblat',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: 'Doa',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month_rounded),
            label: 'Takwim',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'Tetapan',
          ),
        ],
      ),
    );
  }
}
