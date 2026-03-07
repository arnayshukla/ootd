import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/analytics_service.dart';
import '../../../services/sync_service.dart';
import '../../wardrobe/screens/home_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
              const Spacer(flex: 2),

              // App Logo/Icon
              Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      color: const Color(
                        0xFF8B5CF6,
                      ), // Flat purple to match app icon
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.accent.withValues(alpha: 0.3),
                          blurRadius: 30,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.checkroom_rounded,
                      size: 60,
                      color: Colors.white, // always white — sits on purple bg
                    ),
                  )
                  .animate()
                  .fadeIn(duration: 600.ms)
                  .scale(delay: 200.ms, duration: 400.ms),

              const SizedBox(height: 40),

              // App Name
              Text(
                    'OOTD',
                    style: AppTypography.displayLarge.copyWith(
                      fontSize: 48,
                      letterSpacing: 4,
                    ),
                  )
                  .animate()
                  .fadeIn(delay: 300.ms, duration: 600.ms)
                  .slideY(begin: 0.3, end: 0),

              const SizedBox(height: 12),

              // Tagline
              Text(
                'Outfit of the Day',
                style: AppTypography.titleMedium.copyWith(
                  color: context.colors.textSecondary,
                  letterSpacing: 2,
                ),
              ).animate().fadeIn(delay: 500.ms, duration: 600.ms),

              const SizedBox(height: 40),

              // Description
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Your personal wardrobe assistant.\nPrivate. Smart. Always improving.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyLarge.copyWith(
                    color: context.colors.textSecondary,
                    height: 1.6,
                  ),
                ),
              ).animate().fadeIn(delay: 700.ms, duration: 600.ms),

              const Spacer(flex: 3),

              // Features List
              _buildFeatureRow(
                    context,
                    Icons.lock_outline,
                    'Privacy First',
                    'Your wardrobe stays private',
                  )
                  .animate()
                  .fadeIn(delay: 900.ms, duration: 400.ms)
                  .slideX(begin: -0.2, end: 0),
              const SizedBox(height: 16),
              _buildFeatureRow(
                    context,
                    Symbols.apparel,
                    'Smart Outfits',
                    'Smart outfit suggestions',
                  )
                  .animate()
                  .fadeIn(delay: 1000.ms, duration: 400.ms)
                  .slideX(begin: -0.2, end: 0),
              const SizedBox(height: 16),
              _buildFeatureRow(
                    context,
                    Icons.inventory_2_outlined,
                    'Easy Cataloging',
                    'Organize your wardrobe',
                  )
                  .animate()
                  .fadeIn(delay: 1100.ms, duration: 400.ms)
                  .slideX(begin: -0.2, end: 0),

              const Spacer(flex: 2),

              // Get Started Button
              SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: () async {
                        AnalyticsService.trackOnboardingStarted();
                        await SyncService.markWelcomeViewed();
                        if (context.mounted) {
                          Navigator.of(context).pushReplacement(
                            PageRouteBuilder(
                              pageBuilder:
                                  (context, animation, secondaryAnimation) =>
                                      const HomeScreen(),
                              transitionsBuilder:
                                  (
                                    context,
                                    animation,
                                    secondaryAnimation,
                                    child,
                                  ) {
                                    return FadeTransition(
                                      opacity: animation,
                                      child: child,
                                    );
                                  },
                              transitionDuration: const Duration(
                                milliseconds: 400,
                              ),
                            ),
                          );
                        }
                      },
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Get Started'),
                          SizedBox(width: 8),
                          Icon(Icons.arrow_forward_rounded, size: 20),
                        ],
                      ),
                    ),
                  )
                  .animate()
                  .fadeIn(delay: 1300.ms, duration: 600.ms)
                  .slideY(begin: 0.3, end: 0),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureRow(
    BuildContext context,
    IconData icon,
    String title,
    String subtitle,
  ) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: context.colors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: context.colors.surfaceBorder),
          ),
          child: Icon(icon, color: AppColors.accent, size: 22),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTypography.titleMedium),
              const SizedBox(height: 2),
              Text(subtitle, style: AppTypography.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
