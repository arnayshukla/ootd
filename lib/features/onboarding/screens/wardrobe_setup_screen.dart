import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../wardrobe/screens/home_screen.dart';
import 'add_items_screen.dart';

class WardrobeSetupScreen extends ConsumerStatefulWidget {
  final AddItemsMode mode;

  const WardrobeSetupScreen({
    super.key,
    this.mode = AddItemsMode.standardAdd,
  });

  @override
  ConsumerState<WardrobeSetupScreen> createState() =>
      _WardrobeSetupScreenState();
}

class _WardrobeSetupScreenState extends ConsumerState<WardrobeSetupScreen> {
  int _selectedOption = 1; // 0: Individual photos, 1: Full body photo

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Build Your Wardrobe'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Let's add your clothes",
                style: AppTypography.headlineLarge,
              ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.2, end: 0),

              const SizedBox(height: 8),

              Text(
                'Add at least ${AppConstants.minClothingItems} items to get started',
                style: AppTypography.bodyMedium,
              ).animate().fadeIn(delay: 100.ms, duration: 400.ms),

              const SizedBox(height: 32),

              // Option 2: Full Body Photo (now first)
              _buildOptionCard(
                    index: 1,
                    icon: Icons.person_outline_rounded,
                    title: 'Upload Full Body Photo',
                    description:
                        'Stand with full background visible — our models work best with complete scene context',
                    isRecommended: true,
                  )
                  .animate()
                  .fadeIn(delay: 200.ms, duration: 400.ms) // Adjusted delay
                  .slideX(begin: -0.1, end: 0),

              const SizedBox(height: 16),

              // Option 1: Individual Items (now second)
              _buildOptionCard(
                    index: 0,
                    icon: Icons.add_photo_alternate_outlined,
                    title: 'Add Individual Items',
                    description:
                        'Take photos of each clothing item separately for best accuracy',
                    isRecommended: false,
                  )
                  .animate()
                  .fadeIn(delay: 300.ms, duration: 400.ms) // Adjusted delay
                  .slideX(begin: -0.1, end: 0),

              const Spacer(),

              // Info Box
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.accentColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: context.accentColor.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.lightbulb_outline_rounded,
                      color: context.accentColor,
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'All image processing happens on your device. No data is sent to the cloud.',
                        style: AppTypography.bodySmall.copyWith(
                          color: context.colors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: 400.ms, duration: 400.ms),

              const SizedBox(height: 24),

              // Continue Button
              SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      onPressed: _continue,
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Continue'),
                          SizedBox(width: 8),
                          Icon(Icons.arrow_forward_rounded, size: 20),
                        ],
                      ),
                    ),
                  )
                  .animate()
                  .fadeIn(delay: 500.ms, duration: 400.ms)
                  .slideY(begin: 0.2, end: 0),

              const SizedBox(height: 16),

              // Skip for now
              Center(
                child: TextButton(
                  onPressed: _skipForNow,
                  child: Text(
                    'Skip for now',
                    style: AppTypography.bodyMedium.copyWith(
                      color: context.colors.textTertiary,
                    ),
                  ),
                ),
              ).animate().fadeIn(delay: 600.ms, duration: 400.ms),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOptionCard({
    required int index,
    required IconData icon,
    required String title,
    required String description,
    bool isRecommended = false,
  }) {
    final isSelected = _selectedOption == index;

    return GestureDetector(
      onTap: () => setState(() => _selectedOption = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected
              ? context.accentColor.withValues(alpha: 0.1)
              : context.colors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? context.accentColor
                : context.colors.surfaceBorder,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isSelected
                    ? context.accentColor
                    : context.colors.surfaceLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: isSelected
                    ? Colors
                          .white // always white — sits on purple bg when selected
                    : context.colors.textSecondary,
                size: 28,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      Text(title, style: AppTypography.titleMedium),
                      if (isRecommended)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.success.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Recommended',
                            style: AppTypography.bodySmall.copyWith(
                              color: AppColors.success,
                              fontSize: 10,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(description, style: AppTypography.bodySmall),
                ],
              ),
            ),
            // ignore: deprecated_member_use
            Radio<int>(
              // ignore: deprecated_member_use
              value: index,
              // ignore: deprecated_member_use
              groupValue: _selectedOption,
              // ignore: deprecated_member_use
              onChanged: (value) => setState(() => _selectedOption = value!),
              activeColor: context.accentColor,
            ),
          ],
        ),
      ),
    );
  }

  void _continue() {
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            AddItemsScreen(
              useFullBodyPhoto: _selectedOption == 1,
              mode: widget.mode,
            ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  Future<void> _skipForNow() async {
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              const HomeScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 400),
        ),
        (route) => false,
      );
    }
  }
}
