import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'screens/dashboard_screen.dart';
import 'screens/devices_screen.dart';
import 'screens/quotas_screen.dart';
import 'screens/settings_screen.dart';
import 'services/app_controller.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const K20ManagerApp());
}

class K20ManagerApp extends StatefulWidget {
  const K20ManagerApp({super.key, this.controller});

  final AppController? controller;

  @override
  State<K20ManagerApp> createState() => _K20ManagerAppState();
}

class _K20ManagerAppState extends State<K20ManagerApp> {
  late final AppController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? AppController();
    if (!_controller.isInitialized) {
      _controller.init();
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final isDark = _controller.settings.isDarkMode;
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'راوتر K20',
          locale: const Locale('ar', 'EG'),
          supportedLocales: const [Locale('ar', 'EG'), Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: _HomeShell(controller: _controller),
          ),
        );
      },
    );
  }
}

class _HomeShell extends StatefulWidget {
  const _HomeShell({required this.controller});

  final AppController controller;

  @override
  State<_HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<_HomeShell> {
  int _tabIndex = 0;

  static const _titles = [
    'راوتر K20 — الباقة',
    'الأجهزة والحظر',
    'توزيع الحصص',
    'الإعدادات والفحص',
  ];

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final status = c.status;
    final onlineColor = status.isDemo
        ? AppColors.violet
        : status.isReachable
            ? AppColors.emerald
            : AppColors.amber;

    final screens = [
      DashboardScreen(
        controller: c,
        onNavigateToTab: (idx) => setState(() => _tabIndex = idx),
      ),
      DevicesScreen(controller: c),
      QuotasScreen(controller: c),
      SettingsScreen(controller: c),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.emerald.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                Icons.router_rounded,
                color: AppColors.emerald,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Text(_titles[_tabIndex]),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: onlineColor,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: onlineColor.withValues(alpha: 0.55),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  status.isDemo
                      ? 'تجريبي'
                      : status.isReachable
                          ? 'متصل'
                          : 'أوفلاين',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: onlineColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: c.isInitialized
          ? IndexedStack(
              index: _tabIndex,
              children: screens,
            )
          : const Center(
              child: CircularProgressIndicator(color: AppColors.emerald),
            ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'الرئيسية',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: c.onlineCount > 0,
              label: Text('${c.onlineCount}'),
              backgroundColor: AppColors.emerald,
              textColor: const Color(0xFF042117),
              child: const Icon(Icons.devices_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: c.onlineCount > 0,
              label: Text('${c.onlineCount}'),
              backgroundColor: AppColors.emerald,
              textColor: const Color(0xFF042117),
              child: const Icon(Icons.devices_rounded),
            ),
            label: 'الأجهزة',
          ),
          const NavigationDestination(
            icon: Icon(Icons.pie_chart_outline_rounded),
            selectedIcon: Icon(Icons.pie_chart_rounded),
            label: 'الحصص',
          ),
          const NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'الإعدادات',
          ),
        ],
      ),
    );
  }
}
