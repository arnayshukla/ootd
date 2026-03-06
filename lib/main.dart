import 'dart:async' show unawaited;
import 'dart:ui' show PlatformDispatcher;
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
  // Catch unhandled errors from any isolate so they appear in logs
  // and never silently kill the app.
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('OOTD FATAL: $error\n$stack');
    return false; // Don't swallow — let the error propagate so we can see it
  };

  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    debugPrint('OOTD ERROR: ${details.exceptionAsString()}');
  };

  await Hive.initFlutter();
  Hive.registerAdapter(UserProfileAdapter());
  Hive.registerAdapter(ClothingItemAdapter());
  Hive.registerAdapter(OutfitAdapter());

  await DatabaseService.init();
  await SyncService.init();
  await TourService.instance.init();

  // Fire-and-forget — analytics must never block app startup
  final analyticsEnabled = SyncService.preferences?.analyticsEnabled ?? true;
  unawaited(
    AnalyticsService.init(
      analyticsEnabled: analyticsEnabled,
    ).catchError((e) => debugPrint('Analytics init failed: $e')),
  );

  runApp(const ProviderScope(child: OotdApp()));
}

class OotdApp extends ConsumerWidget {
  const OotdApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasViewedWelcome = ref.watch(hasViewedWelcomeProvider);

    return MaterialApp(
      title: 'OOTD',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      navigatorObservers: [PosthogObserver()],
      home: hasViewedWelcome.when(
        data: (seen) => seen ? const HomeScreen() : const WelcomeScreen(),
        loading: () =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (_, __) => const WelcomeScreen(),
      ),
    );
  }
}

// Provider to check if welcome screen has been shown.
// Backwards compat: treat users who already completed onboarding as having viewed welcome.
final hasViewedWelcomeProvider = FutureProvider<bool>((ref) async {
  if (SyncService.preferences?.hasViewedWelcome == true) return true;
  // Fallback for users upgrading from previous version
  final profile = await DatabaseService.getUserProfile();
  return profile?.onboardingComplete == true;
});
