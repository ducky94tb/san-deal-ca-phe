import 'package:flutter/material.dart';

import 'deals_screen.dart';
import 'saved_screen.dart';
import 'savings_screen.dart';

/// The app's tabs: all deals, saved deals, and savings.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _tab, children: const [
          DealsScreen(),
          SavedScreen(),
          SavingsScreen(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.local_cafe_outlined),
                selectedIcon: Icon(Icons.local_cafe), label: 'Deal'),
            NavigationDestination(icon: Icon(Icons.bookmark_border),
                selectedIcon: Icon(Icons.bookmark), label: 'Đã lưu'),
            NavigationDestination(icon: Icon(Icons.savings_outlined),
                selectedIcon: Icon(Icons.savings), label: 'Tiết kiệm'),
          ],
        ),
      );
}
