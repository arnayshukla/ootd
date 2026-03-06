import 'dart:math';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/user_profile.dart';
import '../../../services/database_service.dart';
import '../../../services/sync_service.dart';
import '../../../services/tour_service.dart';
import '../../onboarding/screens/profile_setup_screen.dart';
import '../../onboarding/screens/wardrobe_setup_screen.dart';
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

    // Generate outfit callback - triggers generate sheet on outfit screen
    TourService.instance.onGenerateOutfitTapped = () {
      // The OutfitScreen handles this via its own callback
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
      // Wire the post-WoW profile prompt callback
      TourService.instance.onFirstOutfitGenerated = _maybePromptProfileSetup;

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

  /// Show profile setup bottom sheet after user generates their first outfit.
  /// Only shown if the user hasn't entered a name yet.
  void _maybePromptProfileSetup() async {
    final profile = await DatabaseService.getUserProfile();
    if (!mounted) return;
    // Only prompt if no name has been entered (true new user, not an upgrade)
    if (profile == null || (profile.name.isEmpty)) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const ProfileSetupScreen(isModal: true),
      );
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
            icon: const Icon(Icons.person_outline_rounded),
            onPressed: _showProfile,
            tooltip: 'Profile',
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

  void _showProfile() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.surfaceBorder,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 24),

              // Profile Avatar
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.accent, AppColors.accentDark],
                  ),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    _userProfile?.name.substring(0, 1).toUpperCase() ?? 'U',
                    style: AppTypography.displayMedium.copyWith(
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Text(
                _userProfile?.name ?? 'User',
                style: AppTypography.headlineMedium,
              ),
              const SizedBox(height: 4),

              Text(
                '${_userProfile?.age ?? 0} years • ${_userProfile?.heightFormatted ?? ''}',
                style: AppTypography.bodyMedium,
              ),

              const SizedBox(height: 24),

              // Stats
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildStatColumn(
                    DatabaseService.getClothingItemsCount().toString(),
                    'Items',
                  ),
                  _buildStatColumn(
                    DatabaseService.getAllOutfits().length.toString(),
                    'Outfits',
                  ),
                  _buildStatColumn(
                    DatabaseService.getLaundryItems().length.toString(),
                    'In Laundry',
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Settings
              ListTile(
                leading: const Icon(
                  Icons.settings_outlined,
                  color: AppColors.textSecondary,
                ),
                title: const Text('Settings'),
                trailing: const Icon(
                  Icons.chevron_right,
                  color: AppColors.textTertiary,
                ),
                onTap: () async {
                  Navigator.pop(context);
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SettingsScreen()),
                  );
                  // Reload profile after returning from settings
                  _loadUserProfile();
                },
              ),

              ListTile(
                leading: const Icon(
                  Icons.info_outline,
                  color: AppColors.textSecondary,
                ),
                title: const Text('About'),
                trailing: const Icon(
                  Icons.chevron_right,
                  color: AppColors.textTertiary,
                ),
                onTap: () {
                  Navigator.pop(context);
                  _showAbout();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatColumn(String value, String label) {
    return Column(
      children: [
        Text(value, style: AppTypography.headlineLarge),
        const SizedBox(height: 4),
        Text(label, style: AppTypography.bodySmall),
      ],
    );
  }

  void _showAbout() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('OOTD'),
        content: const Text(
          'Outfit of the Day\nVersion 1.0.0\n\nA wardrobe app with smart outfit suggestions.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
