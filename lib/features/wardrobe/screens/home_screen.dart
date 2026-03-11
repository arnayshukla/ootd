import 'dart:math';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/user_profile.dart';
import '../../../services/database_service.dart';
import '../../../services/sync_service.dart';
import '../../../services/tour_service.dart';
import '../../onboarding/screens/wardrobe_setup_screen.dart';
import '../../outfit/screens/outfit_screen.dart';
import '../../outfit/screens/generate_outfit_screen.dart';
import '../../laundry/screens/laundry_screen.dart';
import '../../trip/screens/trip_input_screen.dart';
import 'profile_edit_screen.dart';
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
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    TourService.instance.refreshKeys();
    _currentIndex = widget.initialTab;
    _loadUserProfile();
    // Register and sync returning users
    if (SyncService.isCloudSyncEnabled) {
      SyncService.registerAndSync();
    }

    // Initialize screens once so IndexedStack doesn't recreate keys
    _screens = [
      const WardrobeScreen(),
      const OutfitScreen(),
      const TripInputScreen(),
      const LaundryScreen(),
    ];

    // Fire addFirstItem tip after a short breathing room on first load
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 700), () {
        if (mounted) _showTipForTab(0);
      });
    });
  }

  /// Fire the contextual tip for [tabIndex] if it hasn't been seen yet.
  /// Called on initial load (tab 0) and whenever the user taps a different tab.
  void _showTipForTab(int tabIndex) {
    if (!mounted) return;
    Future.delayed(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      switch (tabIndex) {
        case 0:
          TourService.instance.showTipIfNeeded(
            AppTip.addFirstItem,
            context,
            targetKey: TourService.instance.addItemFabKey,
            condition: () => DatabaseService.getClothingItemsCount() == 0,
            onSpotlightTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const WardrobeSetupScreen()),
              );
            },
            onActionTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const WardrobeSetupScreen()),
              );
            },
          );
          break;
        case 1:
          TourService.instance.showTipIfNeeded(
            AppTip.createOutfit,
            context,
            targetKey: TourService.instance.createOutfitFabKey,
            condition: () => DatabaseService.getClothingItemsCount() > 0,
            onSpotlightTap: () => _navigateToGenerateOutfit(),
            onActionTap: () => _navigateToGenerateOutfit(),
          );
          break;
        case 3:
          final size = MediaQuery.of(context).size;
          final tabWidth = size.width / 4;
          TourService.instance.showTipIfNeeded(
            AppTip.laundryTracking,
            context,
            targetPosition: TargetPosition(
              // Shrink width slightly and nudge inward so ripple stays on-screen
              Size(tabWidth - 24, 56),
              Offset(tabWidth * 3 + 12, size.height - 80),
            ),
          );
          break;
      }
    });
  }

  Future<void> _loadUserProfile() async {
    final profile = await DatabaseService.getUserProfile();
    if (mounted) {
      setState(() => _userProfile = profile);
    }
  }

  /// Navigate to GenerateOutfitScreen. Used by createOutfit tip and FAB.
  /// On return, refreshes outfit list and schedules completeProfile tip.
  void _navigateToGenerateOutfit() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const GenerateOutfitScreen()))
        .then((_) {
          if (!mounted) return;
          // Refresh outfits manually via global event or let Provider handle it
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            Future.delayed(const Duration(milliseconds: 400), () {
              if (!mounted) return;
              // ignore: use_build_context_synchronously
              if (ModalRoute.of(context)?.isCurrent != true) return;
              TourService.instance.showTipIfNeeded(
                AppTip.completeProfile,
                // ignore: use_build_context_synchronously
                context,
                targetKey: TourService.instance.settingsIconKey,
                onSpotlightTap: () async {
                  final navigator = Navigator.of(context);
                  var profile = await DatabaseService.getUserProfile();
                  profile ??= UserProfile(
                    name: '',
                    age: 0,
                    height: 0,
                    weight: 0,
                    onboardingComplete: true,
                  );
                  // ignore: use_build_context_synchronously
                  if (!context.mounted) return;
                  navigator.push(
                    MaterialPageRoute(
                      builder: (_) =>
                          ProfileEditScreen(currentProfile: profile!),
                    ),
                  );
                  _loadUserProfile();
                },
                onActionTap: () async {
                  final navigator = Navigator.of(context);
                  var profile = await DatabaseService.getUserProfile();
                  profile ??= UserProfile(
                    name: '',
                    age: 0,
                    height: 0,
                    weight: 0,
                    onboardingComplete: true,
                  );
                  // ignore: use_build_context_synchronously
                  if (!context.mounted) return;
                  navigator.push(
                    MaterialPageRoute(
                      builder: (_) =>
                          ProfileEditScreen(currentProfile: profile!),
                    ),
                  );
                  _loadUserProfile();
                },
              );
            });
          });
        });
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
            color: context.colors.textSecondary,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _buildTitle(),
        actions: [
          IconButton(
            key: TourService
                .instance
                .settingsIconKey, // used by completeProfile tip
            icon: const Icon(Icons.settings_outlined),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
              _loadUserProfile();
              // Re-evaluate tips in case user reset them in settings
              Future.delayed(const Duration(milliseconds: 600), () {
                if (mounted) _showTipForTab(_currentIndex);
              });
            },
            tooltip: 'Settings',
          ),
        ],
      ),
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: context.colors.surfaceBorder, width: 1),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) {
            ScaffoldMessenger.of(context).clearSnackBars();
            setState(() {
              _currentIndex = index;
            });
            _showTipForTab(index);
          },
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
              icon: Icon(Icons.flight_outlined),
              activeIcon: Icon(Icons.flight),
              label: 'Trips',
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
