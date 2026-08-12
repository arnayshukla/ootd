import 'package:flutter/material.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';

import '../../../core/theme/app_theme.dart';
import '../../outfit/screens/outfit_screen.dart';
import '../../studio/screens/create_screen.dart';
import '../../studio/screens/studio_screen.dart';
import 'wardrobe_screen.dart';

class HomeScreen extends StatefulWidget {
  final int initialTab;
  final String? initialStudioAnchorItemId;

  const HomeScreen({
    super.key,
    this.initialTab = 0,
    this.initialStudioAnchorItemId,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late int _currentIndex;
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTab.clamp(0, 2);
    _screens = const [WardrobeScreen(), CreateScreen(), OutfitScreen()];
    if (widget.initialStudioAnchorItemId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => StudioScreen(
              initialAnchorItemId: widget.initialStudioAnchorItemId,
            ),
          ),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: context.colors.surface,
          border: Border(top: BorderSide(color: context.colors.surfaceBorder)),
        ),
        child: NavigationBar(
          height: 70,
          backgroundColor: context.colors.surface,
          indicatorColor: AppColors.moss,
          selectedIndex: _currentIndex,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (index) =>
              setState(() => _currentIndex = index),
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.checkroom_outlined),
              selectedIcon: const Icon(Icons.checkroom, color: Colors.white),
              label: 'Wardrobe',
            ),
            NavigationDestination(
              icon: Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppColors.coral,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.add, color: Colors.white),
              ),
              selectedIcon: Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppColors.butter,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.checkroom, color: Color(0xFF403817)),
              ),
              label: 'Create',
            ),
            NavigationDestination(
              icon: const Icon(Symbols.apparel),
              selectedIcon: const Icon(
                Symbols.apparel,
                fill: 1,
                color: Colors.white,
              ),
              label: 'Looks',
            ),
          ],
        ),
      ),
    );
  }
}
