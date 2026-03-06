import 'dart:math';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/user_profile.dart';
import '../../../services/database_service.dart';
import '../../../services/sync_service.dart';
import '../../outfit/screens/outfit_screen.dart';
import '../../laundry/screens/laundry_screen.dart';

import 'wardrobe_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  final int initialTab;

  const HomeScreen({super.key, this.initialTab = 0});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  late int _currentIndex;
  UserProfile? _userProfile;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialTab;
    _loadUserProfile();
    // Register and sync returning users
    if (SyncService.isCloudSyncEnabled) {
      SyncService.registerAndSync();
    }
  }

  Future<void> _loadUserProfile() async {
    final profile = await DatabaseService.getUserProfile();
    if (mounted) {
      setState(() => _userProfile = profile);
    }
  }

  Widget _buildTitle() {
    if (_userProfile == null) return const Text('OOTD');

    final greeting = _getGreeting();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$greeting,',
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        Text(
          _userProfile!.name,
          style: AppTypography.headlineMedium.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  String _getGreeting() {
    const greetings = [
      'Hi',
      'Hey',
      'Hello',
      'Hey there',
      'Hi there',
      'Welcome back',
      'Good to see you',
      'Ready to style?',
    ];
    final random = Random();
    return greetings[random.nextInt(greetings.length)];
  }

  // Screen list
  final screens = const [WardrobeScreen(), OutfitScreen(), LaundryScreen()];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _buildTitle(),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
              _loadUserProfile();
            },
            tooltip: 'Settings',
          ),
        ],
      ),
      body: IndexedStack(index: _currentIndex, children: screens),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: AppColors.surfaceBorder, width: 1),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) => setState(() => _currentIndex = index),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.checkroom_outlined),
              activeIcon: Icon(Icons.checkroom),
              label: 'Wardrobe',
            ),
            BottomNavigationBarItem(
              icon: Icon(Symbols.apparel),
              activeIcon: Icon(Symbols.apparel, fill: 1),
              label: 'Outfits',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.local_laundry_service_outlined),
              activeIcon: Icon(Icons.local_laundry_service),
              label: 'Laundry',
            ),
          ],
        ),
      ),
    );
  }
}
