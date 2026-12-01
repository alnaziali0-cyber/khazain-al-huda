import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/icons/app_icons.dart';

class AppShell extends StatelessWidget {
  const AppShell({required this.child, required this.location, super.key});

  final Widget child;
  final String location;

  static const _paths = [
    '/',
    '/audio',
    '/sections',
    '/favorites',
    '/wallpapers',
    '/settings',
  ];

  int? _selectedIndex(String currentLocation) {
    final exact = _paths.indexOf(currentLocation);
    if (exact >= 0) return exact;
    if (currentLocation.startsWith('/audio/')) return 1;
    if (currentLocation.startsWith('/settings/') ||
        currentLocation == '/content-updates') {
      return 5;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final selectedIndex = _selectedIndex(location);
    return Scaffold(
      body: child,
      bottomNavigationBar: selectedIndex == null
          ? null
          : NavigationBar(
              height: 68,
              selectedIndex: selectedIndex,
              onDestinationSelected: (index) => context.go(_paths[index]),
              destinations: const [
                NavigationDestination(
                  icon: Icon(AppIcons.mosque),
                  selectedIcon: Icon(AppIcons.mosque),
                  label: 'الرئيسية',
                ),
                NavigationDestination(
                  icon: Icon(AppIcons.audio),
                  selectedIcon: Icon(AppIcons.audio),
                  label: 'الصوتيات',
                ),
                NavigationDestination(
                  icon: Icon(AppIcons.sections),
                  selectedIcon: Icon(AppIcons.sections),
                  label: 'الأقسام',
                ),
                NavigationDestination(
                  icon: Icon(AppIcons.favorites),
                  selectedIcon: Icon(AppIcons.favorites),
                  label: 'المفضلة',
                ),
                NavigationDestination(
                  icon: Icon(AppIcons.wallpaper),
                  selectedIcon: Icon(AppIcons.wallpaper),
                  label: 'الخلفيات',
                ),
                NavigationDestination(
                  icon: Icon(AppIcons.settings),
                  selectedIcon: Icon(AppIcons.settings),
                  label: 'الإعدادات',
                ),
              ],
            ),
    );
  }
}
