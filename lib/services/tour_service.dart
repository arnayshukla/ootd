import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';
import '../core/theme/app_theme.dart';

/// Service for managing the interactive app tour
class TourService {
  static final TourService instance = TourService._();
  TourService._();

  // Hive box for persisting tour state
  static const String _boxName = 'tour_settings';
  static const String _completedKey = 'tour_completed';
  
  Box? _box;
  TutorialCoachMark? _tutorialCoachMark;
  
  // GlobalKeys for target widgets - these will be assigned by the widgets
  final GlobalKey addItemFabKey = GlobalKey();
  final GlobalKey wardrobeTabKey = GlobalKey();
  final GlobalKey outfitTabKey = GlobalKey();
  final GlobalKey laundryTabKey = GlobalKey();
  final GlobalKey newOutfitFabKey = GlobalKey();
  final GlobalKey recoveryEmailKey = GlobalKey();
  final GlobalKey settingsButtonKey = GlobalKey();
  
  // Callbacks for navigation during tour
  VoidCallback? onNavigateToOutfits;
  VoidCallback? onNavigateToLaundry;
  VoidCallback? onNavigateToSettings;
  VoidCallback? onNavigateToWardrobe;

  /// Initialize the tour service
  Future<void> init() async {
    _box = await Hive.openBox(_boxName);
  }

  /// Check if the tour has been completed
  bool get hasCompletedTour {
    return _box?.get(_completedKey, defaultValue: false) ?? false;
  }

  /// Check if the tour should be shown
  bool get shouldShowTour => !hasCompletedTour;

  /// Mark the tour as completed
  Future<void> markTourComplete() async {
    await _box?.put(_completedKey, true);
  }

  /// Reset the tour (for replay from settings)
  Future<void> resetTour() async {
    await _box?.put(_completedKey, false);
  }

  /// Start the interactive tour
  void startTour(BuildContext context, {bool isReplay = false}) {
    final targets = _buildTargets(context);
    
    if (targets.isEmpty) {
      debugPrint('Tour: No valid targets found');
      return;
    }

    _tutorialCoachMark = TutorialCoachMark(
      targets: targets,
      colorShadow: Colors.black,
      opacityShadow: 0.85,
      paddingFocus: 10,
      hideSkip: false,
      skipWidget: _buildSkipButton(),
      onFinish: () {
        debugPrint('Tour: Finished');
        if (!isReplay) {
          markTourComplete();
        }
      },
      onSkip: () {
        debugPrint('Tour: Skipped');
        if (!isReplay) {
          markTourComplete();
        }
        return true;
      },
      onClickTarget: (target) {
        debugPrint('Tour: Clicked target ${target.identify}');
        _handleTargetClick(target.identify);
      },
    );

    _tutorialCoachMark!.show(context: context);
  }

  /// Handle navigation when a target is clicked
  void _handleTargetClick(dynamic identify) {
    switch (identify) {
      case 'outfit_tab':
        onNavigateToOutfits?.call();
        break;
      case 'laundry_tab':
        onNavigateToLaundry?.call();
        break;
      case 'settings_button':
        onNavigateToSettings?.call();
        break;
      case 'wardrobe_tab':
        onNavigateToWardrobe?.call();
        break;
    }
  }

  /// Build the skip button widget
  Widget _buildSkipButton() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Text(
        'Skip Tour',
        style: AppTypography.labelMedium.copyWith(
          color: AppColors.textSecondary,
        ),
      ),
    );
  }

  /// Build all tour targets
  List<TargetFocus> _buildTargets(BuildContext context) {
    final targets = <TargetFocus>[];

    // Target 1: Add Item FAB (Wardrobe screen)
    if (addItemFabKey.currentContext != null) {
      targets.add(
        TargetFocus(
          identify: 'add_item_fab',
          keyTarget: addItemFabKey,
          alignSkip: Alignment.topRight,
          enableOverlayTab: true,
          contents: [
            TargetContent(
              align: ContentAlign.top,
              builder: (context, controller) => _buildTooltipContent(
                icon: Icons.add_photo_alternate,
                title: 'Add Your Wardrobe',
                body: 'Tap here to add clothing items. Take a full-body photo and our AI will detect each piece automatically!',
                stepNumber: 1,
                totalSteps: 6,
                onNext: () => controller.next(),
              ),
            ),
          ],
          shape: ShapeLightFocus.RRect,
          radius: 16,
        ),
      );
    }

    // Target 2: Outfits Tab
    if (outfitTabKey.currentContext != null) {
      targets.add(
        TargetFocus(
          identify: 'outfit_tab',
          keyTarget: outfitTabKey,
          alignSkip: Alignment.topRight,
          enableOverlayTab: true,
          contents: [
            TargetContent(
              align: ContentAlign.top,
              builder: (context, controller) => _buildTooltipContent(
                icon: Icons.auto_awesome,
                title: 'AI Outfit Generation',
                body: 'Once you have items in your wardrobe, tap here to get AI-powered outfit suggestions based on occasion and time of day.',
                stepNumber: 2,
                totalSteps: 6,
                onNext: () => controller.next(),
              ),
            ),
          ],
          shape: ShapeLightFocus.RRect,
          radius: 8,
        ),
      );
    }

    // Target 3: New Outfit FAB
    if (newOutfitFabKey.currentContext != null) {
      targets.add(
        TargetFocus(
          identify: 'new_outfit_fab',
          keyTarget: newOutfitFabKey,
          alignSkip: Alignment.topRight,
          enableOverlayTab: true,
          contents: [
            TargetContent(
              align: ContentAlign.top,
              builder: (context, controller) => _buildTooltipContent(
                icon: Icons.style,
                title: 'Generate Outfits',
                body: 'Tap "New Outfit" to generate AI suggestions. You can lock specific categories like "Must include a Kurta" for personalized results!',
                stepNumber: 3,
                totalSteps: 6,
                onNext: () => controller.next(),
              ),
            ),
          ],
          shape: ShapeLightFocus.RRect,
          radius: 16,
        ),
      );
    }

    // Target 4: Laundry Tab
    if (laundryTabKey.currentContext != null) {
      targets.add(
        TargetFocus(
          identify: 'laundry_tab',
          keyTarget: laundryTabKey,
          alignSkip: Alignment.topRight,
          enableOverlayTab: true,
          contents: [
            TargetContent(
              align: ContentAlign.top,
              builder: (context, controller) => _buildTooltipContent(
                icon: Icons.local_laundry_service,
                title: 'Track Laundry',
                body: 'Items automatically move here after being worn. Mark them as washed to return them to your available wardrobe.',
                stepNumber: 4,
                totalSteps: 6,
                onNext: () => controller.next(),
              ),
            ),
          ],
          shape: ShapeLightFocus.RRect,
          radius: 8,
        ),
      );
    }

    // Target 5: Settings Button
    if (settingsButtonKey.currentContext != null) {
      targets.add(
        TargetFocus(
          identify: 'settings_button',
          keyTarget: settingsButtonKey,
          alignSkip: Alignment.topLeft,
          enableOverlayTab: true,
          contents: [
            TargetContent(
              align: ContentAlign.bottom,
              builder: (context, controller) => _buildTooltipContent(
                icon: Icons.settings,
                title: 'Settings & Recovery',
                body: 'Access your profile, sync settings, and set up a recovery email to backup your wardrobe across devices.',
                stepNumber: 5,
                totalSteps: 6,
                onNext: () => controller.next(),
              ),
            ),
          ],
          shape: ShapeLightFocus.Circle,
        ),
      );
    }

    // Target 6: Recovery Email (if visible)
    if (recoveryEmailKey.currentContext != null) {
      targets.add(
        TargetFocus(
          identify: 'recovery_email',
          keyTarget: recoveryEmailKey,
          alignSkip: Alignment.topRight,
          enableOverlayTab: true,
          contents: [
            TargetContent(
              align: ContentAlign.bottom,
              builder: (context, controller) => _buildTooltipContent(
                icon: Icons.backup,
                title: 'Backup Your Wardrobe',
                body: 'Add a recovery email to sync your wardrobe to the cloud. You can restore your data on any device!',
                stepNumber: 6,
                totalSteps: 6,
                onNext: () => controller.next(),
                isLast: true,
              ),
            ),
          ],
          shape: ShapeLightFocus.RRect,
          radius: 12,
        ),
      );
    }

    return targets;
  }

  /// Build the styled tooltip content
  Widget _buildTooltipContent({
    required IconData icon,
    required String title,
    required String body,
    required int stepNumber,
    required int totalSteps,
    required VoidCallback onNext,
    bool isLast = false,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.accent.withOpacity(0.5), width: 2),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withOpacity(0.2),
            blurRadius: 20,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with icon and step indicator
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.accent.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: AppColors.accent, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.titleLarge.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.accent.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$stepNumber/$totalSteps',
                  style: AppTypography.labelMedium.copyWith(
                    color: AppColors.accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          
          // Body text
          Text(
            body,
            style: AppTypography.bodyMedium.copyWith(
              color: AppColors.textSecondary,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          
          // Progress dots and next button
          Row(
            children: [
              // Progress dots
              Row(
                children: List.generate(totalSteps, (index) {
                  final isActive = index < stepNumber;
                  final isCurrent = index == stepNumber - 1;
                  return Container(
                    width: isCurrent ? 20 : 8,
                    height: 8,
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(
                      color: isActive ? AppColors.accent : AppColors.surfaceBorder,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              ),
              const Spacer(),
              
              // Next/Done button
              GestureDetector(
                onTap: onNext,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isLast ? 'Done' : 'Next',
                        style: AppTypography.labelLarge.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        isLast ? Icons.check : Icons.arrow_forward,
                        color: Colors.white,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Dispose resources
  void dispose() {
    _tutorialCoachMark?.finish();
  }
}
