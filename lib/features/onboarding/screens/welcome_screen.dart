import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/theme/app_theme.dart';
import 'app_tour_screen.dart';
import 'profile_setup_screen.dart';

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
                      gradient: const LinearGradient(
                        colors: [AppColors.accent, AppColors.accentDark],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.accent.withValues(alpha: 0.3),
                          blurRadius: 30,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.checkroom_rounded,
                      size: 60,
                      color: AppColors.textPrimary,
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
                  color: AppColors.textSecondary,
                  letterSpacing: 2,
                ),
              ).animate().fadeIn(delay: 500.ms, duration: 600.ms),

              const SizedBox(height: 40),

              // Description
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Your personal wardrobe assistant.\nPrivate. Smart. On-device AI.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyLarge.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.6,
                  ),
                ),
              ).animate().fadeIn(delay: 700.ms, duration: 600.ms),

              const Spacer(flex: 3),

              // Features List
              _buildFeatureRow(
                    Icons.lock_outline,
                    'Privacy First',
                    '100% on-device processing',
                  )
                  .animate()
                  .fadeIn(delay: 900.ms, duration: 400.ms)
                  .slideX(begin: -0.2, end: 0),
              const SizedBox(height: 16),
              _buildFeatureRow(
                    Icons.auto_awesome,
                    'AI-Powered',
                    'Smart outfit suggestions',
                  )
                  .animate()
                  .fadeIn(delay: 1000.ms, duration: 400.ms)
                  .slideX(begin: -0.2, end: 0),
              const SizedBox(height: 16),
              _buildFeatureRow(
                    Icons.style_outlined,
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
                        // Show app tour first
                        final shouldContinue = await Navigator.of(context)
                            .push<bool>(
                              MaterialPageRoute(
                                builder: (context) => const AppTourScreen(),
                              ),
                            );

                        // After tour completes, go to profile setup
                        if (shouldContinue == true && context.mounted) {
                          Navigator.of(context).pushReplacement(
                            PageRouteBuilder(
                              pageBuilder:
                                  (context, animation, secondaryAnimation) =>
                                      const ProfileSetupScreen(),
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

  Widget _buildFeatureRow(IconData icon, String title, String subtitle) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.surfaceBorder),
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
