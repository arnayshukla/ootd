import 'dart:math';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/user_profile.dart';
import '../../../services/database_service.dart';
import '../../../services/sync_service.dart';
import '../../../services/tour_service.dart';
import '../../onboarding/screens/wardrobe_setup_screen.dart';
import '../../outfit/screens/outfit_screen.dart';
import '../../laundry/screens/laundry_screen.dart';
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
  late final GlobalKey _settingsKey;

  @override
  void initState() {
    super.initState();
    TourService.instance.refreshKeys();
    _settingsKey = TourService.instance.settingsButtonKey;
    _currentIndex = widget.initialTab;
    _loadUserProfile();
    _setupTourCallbacks();
    _checkAndShowTour();
    // Returning users land here after onboarding is already complete.
    // Register and sync with their real profile data.
    if (SyncService.isCloudSyncEnabled) {
      SyncService.registerAndSync();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Store context for tour service to use
    TourService.instance.setHomeContext(context);
  }

  void _setupTourCallbacks() {
    // Navigation callbacks
    TourService.instance.onNavigateToOutfits = () {
      if (mounted) {
        setState(() => _currentIndex = 1);
      }
    };

    // Add item callback - triggers add items screen
    TourService.instance.onAddItemTapped = () {
      _navigateToAddItems();
    };

    // Generate outfit callback
    TourService.instance.onGenerateOutfitTapped = () {
      // The OutfitScreen handles this via its own callback
    };

    // Last tour step CTA — opens ProfileEditScreen so user can set up their profile
    TourService.instance.navigateToSettings = () async {
      if (!mounted) return;
      var profile = await DatabaseService.getUserProfile();
      if (profile == null) {
        profile = UserProfile(
          name: '',
          age: 0,
          height: 0,
          weight: 0,
          onboardingComplete: true,
        );
        await DatabaseService.saveUserProfile(profile);
      }
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ProfileEditScreen(currentProfile: profile!),
        ),
      );
      _loadUserProfile();
    };
  }

  void _navigateToAddItems() {
    // Navigate to add items screen
    Navigator.of(context)
        .push(
          MaterialPageRoute(builder: (context) => const WardrobeSetupScreen()),
        )
        .then((_) {
          if (!mounted) return;
          // Refresh the wardrobe screen
          setState(() {});
          // When returning, check if items were added and advance tour
          final itemCount = DatabaseService.getClothingItemsCount();
          if (itemCount > 0 &&
              TourService.instance.currentPhase == TourPhase.addItems) {
            // Pass the current mounted context
            TourService.instance.onItemsAdded(
              context,
              wardrobeItems: DatabaseService.getAvailableItems(),
            );
          }
        });
  }

  void _checkAndShowTour() {
    // Show tour if user hasn't completed it yet
    if (TourService.instance.shouldShowTour) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) {
            TourService.instance.setHomeContext(context);
            TourService.instance.startTour(context);
          }
        });
      });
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
            key: _settingsKey,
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
