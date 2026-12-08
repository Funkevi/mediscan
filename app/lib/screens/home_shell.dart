import 'package:flutter/material.dart';

import 'history_screen.dart';
import 'medicines_screen.dart';
import 'scan_screen.dart';
import 'settings_screen.dart';
import 'trends_screen.dart';
import '../main.dart' show brandGradient;
import '../widgets/app_scope.dart';

/// Bottom navigation on phones, a side rail on tablets, desktop and web.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _dests = [
    (Icons.home_outlined, Icons.home_rounded, 'Home'),
    (Icons.folder_outlined, Icons.folder_rounded, 'Reports'),
    (Icons.insights_outlined, Icons.insights_rounded, 'Trends'),
    (Icons.medication_outlined, Icons.medication_rounded, 'Medicines'),
    (Icons.settings_outlined, Icons.settings_rounded, 'Settings'),
  ];

  void _go(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final pages = [
      ScanScreen(
        onSaved: () => _go(1),
        onOpenHistory: () => _go(1),
        onOpenMedicines: () => _go(3),
        onOpenSettings: () => _go(4),
      ),
      HistoryScreen(onScan: () => _go(0)),
      TrendsScreen(onScan: () => _go(0)),
      const MedicinesScreen(),
      const SettingsScreen(),
    ];
    final wide = MediaQuery.sizeOf(context).width >= 720;
    final body = IndexedStack(index: _index, children: pages);
    final cs = Theme.of(context).colorScheme;

    if (wide) {
      return Scaffold(
        body: Row(children: [
          GlassBar(child: NavigationRail(
            selectedIndex: _index,
            onDestinationSelected: _go,
            labelType: NavigationRailLabelType.all,
            minWidth: 88,
            leading: Padding(
              padding: const EdgeInsets.fromLTRB(0, 20, 0, 24),
              child: Column(children: [
                Container(
                  width: 44, height: 44,
                  decoration: BoxDecoration(
                    gradient: brandGradient,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.monitor_heart_rounded, color: Colors.white),
                ),
                const SizedBox(height: 6),
                Text('MediScan', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: cs.primary)),
              ]),
            ),
            destinations: [
              for (final d in _dests)
                NavigationRailDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: Text(d.$3)),
            ],
          )),
          Expanded(child: body),
        ]),
      );
    }
    return Scaffold(
      extendBody: true,
      body: body,
      bottomNavigationBar: GlassBar(floating: true, child: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _go,
        destinations: [
          for (final d in _dests) NavigationDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: d.$3),
        ],
      )),
    );
  }
}
