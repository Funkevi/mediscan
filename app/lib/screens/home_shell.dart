import 'package:flutter/material.dart';

import 'history_screen.dart';
import 'scan_screen.dart';
import 'settings_screen.dart';
import 'trends_screen.dart';

/// Bottom navigation on phones, a side rail on tablets, desktop and web.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _dests = [
    (Icons.document_scanner_outlined, Icons.document_scanner, 'Scan'),
    (Icons.history_outlined, Icons.history, 'History'),
    (Icons.show_chart_outlined, Icons.show_chart, 'Trends'),
    (Icons.settings_outlined, Icons.settings, 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = [
      ScanScreen(onSaved: () => setState(() => _index = 1)),
      const HistoryScreen(),
      const TrendsScreen(),
      const SettingsScreen(),
    ];
    final wide = MediaQuery.sizeOf(context).width >= 720;
    final body = IndexedStack(index: _index, children: pages);

    if (wide) {
      return Scaffold(
        body: Row(children: [
          NavigationRail(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            labelType: NavigationRailLabelType.all,
            leading: const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Icon(Icons.biotech, size: 32),
            ),
            destinations: [
              for (final d in _dests)
                NavigationRailDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: Text(d.$3)),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: body),
        ]),
      );
    }
    return Scaffold(
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          for (final d in _dests)
            NavigationDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: d.$3),
        ],
      ),
    );
  }
}
