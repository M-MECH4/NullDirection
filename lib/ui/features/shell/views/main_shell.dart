import 'package:flutter/material.dart';

import '../../../../config/app_config.dart';
import '../../../../data/repositories/app_repository.dart';
import '../../../../domain/models/app_user.dart';
import '../../about/views/about_screen.dart';
import '../../home/view_models/dashboard_view_model.dart';
import '../../home/views/home_screen.dart';
import '../../map/views/hazard_map_screen.dart';
import '../../map/views/report_hazard_screen.dart';
import '../../news/views/news_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.repository,
    required this.user,
    required this.onLogout,
  });

  final AppRepository repository;
  final AppUser user;
  final Future<void> Function() onLogout;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late final DashboardViewModel _dashboardViewModel;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _dashboardViewModel = DashboardViewModel(
      repository: widget.repository,
      user: widget.user,
    )..initialize();
  }

  @override
  void dispose() {
    _dashboardViewModel.dispose();
    super.dispose();
  }

  Future<void> _openReportHazard() async {
    final reported = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ReportHazardScreen(viewModel: _dashboardViewModel),
      ),
    );
    if (reported == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hazard submitted and added to the map!'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      HomeScreen(
        viewModel: _dashboardViewModel,
        onOpenMap: () => setState(() => _selectedIndex = 1),
        onOpenNews: () => setState(() => _selectedIndex = 2),
        onReportHazard: _openReportHazard,
      ),
      HazardMapScreen(viewModel: _dashboardViewModel),
      NewsScreen(viewModel: _dashboardViewModel),
      const AboutScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/images/nulldirection_logo.png',
                width: 28,
                height: 28,
              ),
            ),
            const SizedBox(width: 10),
            const Text(AppConfig.appName),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sync Location & Server Data',
            icon: const Icon(Icons.sync_rounded),
            onPressed: () {
              _dashboardViewModel.refreshLocationAndSync();
              _dashboardViewModel.downloadHazards();
              _dashboardViewModel.loadNews();
            },
          ),
          IconButton(
            tooltip: 'Sign Out',
            icon: const Icon(Icons.logout_rounded),
            onPressed: widget.onLogout,
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
          if (index == 2) {
            _dashboardViewModel.loadNews();
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map_rounded),
            label: 'Hazard Map',
          ),
          NavigationDestination(
            icon: Icon(Icons.newspaper_outlined),
            selectedIcon: Icon(Icons.newspaper_rounded),
            label: 'News',
          ),
          NavigationDestination(
            icon: Icon(Icons.info_outline_rounded),
            selectedIcon: Icon(Icons.info_rounded),
            label: 'About',
          ),
        ],
      ),
    );
  }
}
