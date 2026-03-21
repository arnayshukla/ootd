import 'dart:async' show unawaited;
import 'dart:ui' show PlatformDispatcher;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:posthog_flutter/posthog_flutter.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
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

/// Drives light/dark toggle. Seeded from persisted SyncPreferences on startup.
final themeModeProvider = StateProvider<ThemeMode>(
  (_) => ThemeMode.light, // default — overridden in main() after prefs load
);

/// Global key for ScaffoldMessenger to prevent paused route animation timers
final GlobalKey<ScaffoldMessengerState> rootScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

void main() async {
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('OOTD FATAL: $error\n$stack');
    return false;
  };

  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    debugPrint('OOTD ERROR: ${details.exceptionAsString()}');
  };

  await Firebase.initializeApp();
  try {
    await FirebaseAppCheck.instance.activate(
      androidProvider: AndroidProvider.playIntegrity,
      appleProvider: AppleProvider.deviceCheck,
    );
  } catch (e) {
    debugPrint('OOTD WARNING: FirebaseAppCheck failed to activate: $e');
  }

  await Hive.initFlutter();
  Hive.registerAdapter(UserProfileAdapter());
  Hive.registerAdapter(ClothingItemAdapter());
  Hive.registerAdapter(OutfitAdapter());

  await DatabaseService.init();
  await SyncService.init();
  await TourService.instance.init();

  final analyticsEnabled = SyncService.preferences?.analyticsEnabled ?? true;
  unawaited(
    AnalyticsService.init(
      analyticsEnabled: analyticsEnabled,
    ).catchError((e) => debugPrint('Analytics init failed: $e')),
  );

  // Read persisted theme before first frame
  final savedTheme = SyncService.preferences?.themeMode ?? 'light';
  final initialThemeMode = savedTheme == 'dark'
      ? ThemeMode.dark
      : ThemeMode.light;

  runApp(
    ProviderScope(
      overrides: [themeModeProvider.overrideWith((_) => initialThemeMode)],
      child: const OotdApp(),
    ),
  );
}

class OotdApp extends ConsumerWidget {
  const OotdApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasViewedWelcome = ref.watch(hasViewedWelcomeProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'OOTD',
      scaffoldMessengerKey: rootScaffoldMessengerKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      navigatorObservers: [PosthogObserver()],
      builder: (context, child) {
        final brightness = Theme.of(context).brightness;
        final isDark = brightness == Brightness.dark;

        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: isDark ? const [0.0, 0.5, 1.0] : const [0.0, 0.45, 1.0],
              colors: isDark
                  ? const [
                      Color(0xFF06081A),
                      Color(0xFF0B1024),
                      Color(0xFF06081A),
                    ]
                  : const [
                      Color(0xFFFEFEFF), // almost white
                      Color(0xFFF8F2FF), // softer lavender
                      Color(0xFFFEFEFF),
                    ],
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: hasViewedWelcome.when(
        data: (seen) => seen ? const HomeScreen() : const WelcomeScreen(),
        loading: () =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (_, __) => const WelcomeScreen(),
      ),
    );
  }
}

final hasViewedWelcomeProvider = FutureProvider<bool>((ref) async {
  if (SyncService.preferences?.hasViewedWelcome == true) return true;
  final profile = await DatabaseService.getUserProfile();
  return profile?.onboardingComplete == true;
});
