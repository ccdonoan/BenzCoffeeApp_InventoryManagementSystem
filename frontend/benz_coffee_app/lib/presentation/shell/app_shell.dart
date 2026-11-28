import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../screens/auth_screen.dart';
import '../../core/theme/app_theme.dart';
// Import your screens here (we'll create them in the next steps)
import '../screens/dashboard_screen.dart';
import '../screens/inventory_screen.dart';
import '../screens/production_screen.dart';
import '../screens/recipes_screen.dart';
import '../screens/reports_screen.dart';
import '../screens/audit_log_screen.dart';
import '../screens/settings_screen.dart';
import '../../data/repositories/mock_repository.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _activeNavIndex = 0;

  @override
  void initState() {
    super.initState();
    MockDataHub.instance.reloadAll();
  }
  
  final List<String> _screenTitles = [
    'Dashboard', 'Inventory', 'Production', 'Recipes', 
    'REPORTS AND STATISTICS', 'Audit Log', 'Settings'
  ];

  Widget _buildCurrentScreen() {
    switch (_activeNavIndex) {
      case 0: return DashboardScreen(onViewInventory: () => setState(() => _activeNavIndex = 1));
      case 1: return const InventoryScreen();
      case 2: return ProductionScreen(onViewInventory: () => setState(() => _activeNavIndex = 1));
      case 3: return const RecipesScreen();
      case 4: return const ReportsScreen();
      case 5: return const AuditLogScreen();
      case 6: return const SettingsScreen();
      default: return const Center(child: Text('Coming Soon'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isTablet = width < 1180;

    return Scaffold(
      body: Row(
        children: [
          // Sidebar
          Container(
            width: isTablet ? 90 : 272,
            height: double.infinity,
            decoration: const BoxDecoration(color: BenzColors.primaryBrown, borderRadius: BorderRadius.only(topRight: Radius.circular(28))),
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 56,
                  width: double.infinity,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Image.asset(
                        'assets/images/benz_logo_white.png',
                        width: isTablet ? 42 : 54,
                        height: isTablet ? 42 : 54,
                        fit: BoxFit.contain,
                      ),
                      if (!isTablet) ...[
                        const SizedBox(width: 12),
                        const Flexible(
                          child: Text(
                            'BENZ COFFEE',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: BenzColors.white,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const Divider(color: Colors.white38),
                const SizedBox(height: 18),
                _navItem(0, Icons.home_rounded, 'Dashboard', isTablet),
                _navItem(1, Icons.inventory_2_rounded, 'Inventory', isTablet),
                _navItem(2, Icons.precision_manufacturing_rounded, 'Production', isTablet),
                _navItem(3, Icons.restaurant_menu_rounded, 'Recipes', isTablet),
                _navItem(4, Icons.bar_chart_rounded, 'Report', isTablet),
                _navItem(5, Icons.manage_search_rounded, 'Audit Log', isTablet),
                const Spacer(),
                const Divider(color: Colors.white24),
                _navItem(6, Icons.settings_rounded, 'Settings', isTablet),
                _logoutItem(isTablet),
              ],
            ),
          ),
          // Right Side
          Expanded(
            child: Column(
              children: [
                // Top Header
                Container(
                  height: 96,
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  decoration: const BoxDecoration(color: BenzColors.white, borderRadius: BorderRadius.only(bottomLeft: Radius.circular(28), bottomRight: Radius.circular(28)), border: Border(bottom: BorderSide(color: Color(0x15000000)))),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_screenTitles[_activeNavIndex], style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: BenzColors.darkEspresso)),
                          const Text('Benz Coffee Management System', style: TextStyle(fontSize: 13, color: Colors.black54)),
                        ],
                      ),
                      Row(
                        children: [
                          Text(DateFormat('MMMM d, yyyy').format(DateTime.now()).toUpperCase(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: BenzColors.dateColor)),
                          const SizedBox(width: 24),
                          Container(
                            width: 48, height: 48,
                            decoration: const BoxDecoration(color: Color(0xFF141414), shape: BoxShape.circle),
                            alignment: Alignment.center,
                            child: const Text('B', style: TextStyle(color: BenzColors.warmCream, fontSize: 20, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Screen Content
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 20),
                    child: _buildCurrentScreen(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }


  Widget _logoutItem(bool isCompact) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const AuthScreen())),
      child: SizedBox(height: 44, child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(mainAxisAlignment: isCompact ? MainAxisAlignment.center : MainAxisAlignment.start, children: [
          const Icon(Icons.logout_rounded, color: Colors.white, size: 22),
          if (!isCompact) ...[const SizedBox(width: 14), const Text('Log out', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w500))],
        ]),
      )),
    ),
  );

  Widget _navItem(int index, IconData icon, String label, bool isCompact) {
    final isSelected = _activeNavIndex == index;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        onTap: () {
          setState(() => _activeNavIndex = index);
          if (index == 0) MockDataHub.instance.loadDashboard();
        },
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 44,
          decoration: BoxDecoration(
            color: isSelected ? BenzColors.warmCream : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: isCompact ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              Icon(icon, size: 22, color: isSelected ? BenzColors.primaryBrown : BenzColors.white),
              if (!isCompact) ...[
                const SizedBox(width: 14),
                Text(label, style: TextStyle(fontSize: 15, fontWeight: isSelected ? FontWeight.bold : FontWeight.w500, color: isSelected ? BenzColors.primaryBrown : BenzColors.white)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}