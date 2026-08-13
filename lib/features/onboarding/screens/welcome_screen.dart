import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/editorial_ui.dart';
import '../../../services/analytics_service.dart';
import '../../../services/sync_service.dart';
import '../../wardrobe/screens/home_screen.dart';
import '../../wardrobe/screens/wardrobe_import_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  Future<void> _start(BuildContext context) async {
    await AnalyticsService.trackOnboardingStarted();
    await SyncService.markWelcomeViewed();
    if (!context.mounted) return;
    await Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) =>
            const WardrobeImportScreen(entryPoint: 'welcome', firstRun: true),
      ),
    );
  }

  Future<void> _explore(BuildContext context) async {
    await AnalyticsService.trackOnboardingStarted();
    await SyncService.markWelcomeViewed();
    if (!context.mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.moss,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: const Icon(Icons.checkroom, color: Colors.white),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'OOTD',
                        style: AppTypography.titleLarge.copyWith(
                          letterSpacing: 2.4,
                        ),
                      ),
                    ],
                  ).animate().fadeIn(duration: 350.ms),
                  const SizedBox(height: 36),
                  Text(
                        'Your wardrobe,\nready to play.',
                        style: AppTypography.editorialLarge.copyWith(
                          fontSize: 48,
                        ),
                      )
                      .animate()
                      .fadeIn(delay: 120.ms, duration: 450.ms)
                      .slideY(begin: .08, end: 0),
                  const SizedBox(height: 16),
                  Text(
                    'Build looks yourself from clothes you own. Your stylist is there to suggest, swap and explain—never take over.',
                    style: AppTypography.bodyLarge.copyWith(
                      color: context.colors.textSecondary,
                      height: 1.5,
                    ),
                  ).animate().fadeIn(delay: 220.ms),
                  const SizedBox(height: 28),
                  PaperCard(
                    padding: const EdgeInsets.all(18),
                    color: AppColors.butter.withValues(alpha: .48),
                    child: const Column(
                      children: [
                        _WelcomePromise(
                          number: '01',
                          title: 'Remember what you own',
                          message: 'A visual closet that grows at your pace.',
                        ),
                        Divider(height: 28),
                        _WelcomePromise(
                          number: '02',
                          title: 'Make the outfit yourself',
                          message:
                              'A canvas for trying combinations without pressure.',
                        ),
                        Divider(height: 28),
                        _WelcomePromise(
                          number: '03',
                          title: 'Ask for help when you want it',
                          message: 'Suggestions stay optional and editable.',
                        ),
                      ],
                    ),
                  ).animate().fadeIn(delay: 320.ms),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(
                24,
                12,
                24,
                12 + MediaQuery.paddingOf(context).bottom,
              ),
              decoration: BoxDecoration(
                color: context.colors.background,
                border: Border(
                  top: BorderSide(color: context.colors.surfaceBorder),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: () => _start(context),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Add my first pieces'),
                          SizedBox(width: 8),
                          Icon(Icons.arrow_forward, size: 20),
                        ],
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _explore(context),
                    child: const Text('Explore first'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomePromise extends StatelessWidget {
  final String number;
  final String title;
  final String message;

  const _WelcomePromise({
    required this.number,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          number,
          style: AppTypography.labelMedium.copyWith(
            color: AppColors.coral,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTypography.titleMedium),
              const SizedBox(height: 3),
              Text(
                message,
                style: AppTypography.bodySmall.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
