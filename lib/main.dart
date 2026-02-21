import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:posthog_flutter/posthog_flutter.dart';
import 'core/theme/app_theme.dart';
import 'models/user_profile.dart';
import 'models/clothing_item.dart';
import 'models/outfit.dart';
import 'features/onboarding/screens/welcome_screen.dart';
import 'features/wardrobe/screens/home_screen.dart';
import 'services/analytics_service.dart';
import 'services/database_service.dart';
import 'services/sync_service.dart';
import 'services/tour_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Hive
  await Hive.initFlutter();

  // Register Hive adapters
  Hive.registerAdapter(UserProfileAdapter());
  Hive.registerAdapter(ClothingItemAdapter());
  Hive.registerAdapter(OutfitAdapter());

  // Open boxes
  await DatabaseService.init();

  // Initialize sync service (generates device UUID if needed)
  await SyncService.init();

  // Initialize tour service
  await TourService.instance.init();

  // Initialize PostHog analytics (non-fatal — app must start even if this fails)
  try {
    final analyticsEnabled = SyncService.preferences?.analyticsEnabled ?? true;
    await AnalyticsService.init(analyticsEnabled: analyticsEnabled);
  } catch (e) {
    // Analytics failure must never crash the app
    debugPrint('Analytics init failed: $e');
  }

  runApp(const ProviderScope(child: OotdApp()));
}

class OotdApp extends ConsumerWidget {
  const OotdApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasCompletedOnboarding = ref.watch(hasCompletedOnboardingProvider);

    return MaterialApp(
      title: 'OOTD',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      navigatorObservers: [PosthogObserver()],
      home: hasCompletedOnboarding.when(
        data: (completed) =>
            completed ? const HomeScreen() : const WelcomeScreen(),
        loading: () =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (_, __) => const WelcomeScreen(),
      ),
    );
  }
}

// Provider to check onboarding status
final hasCompletedOnboardingProvider = FutureProvider<bool>((ref) async {
  final profile = await DatabaseService.getUserProfile();
  return profile?.onboardingComplete ?? false;
});
