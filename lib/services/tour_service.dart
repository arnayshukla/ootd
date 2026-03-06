import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';
import '../core/theme/app_theme.dart';
import '../models/clothing_item.dart';

/// Tour phases representing the guided experience
enum TourPhase {
  notStarted,
  addItems, // Phase 1: Guide user to add items
  showOutfitsTab, // Phase 2a: Highlight Outfits tab
  generateOutfit, // Phase 2b: Guide user to generate outfit
  featureOverview, // Phase 3: Quick overview of remaining features
  complete,
}

/// Service for managing the interactive app tour
class TourService {
  static final TourService instance = TourService._();
  TourService._();

  // Hive box for persisting tour state
  static const String _boxName = 'tour_settings';
  static const String _phaseKey = 'tour_phase';

  Box? _box;
  TutorialCoachMark? _tutorialCoachMark;

  // Store the home screen context for consistent use
  BuildContext? _homeContext;

  // GlobalKeys for target widgets — regenerated per HomeScreen instance
  // to avoid collisions during route transition overlaps
  GlobalKey addItemFabKey = GlobalKey();
  GlobalKey newOutfitFabKey = GlobalKey();
  GlobalKey settingsButtonKey = GlobalKey();

  /// Create fresh GlobalKeys. Call this in HomeScreen.initState() so that
  /// old and new HomeScreen instances don't share keys during transitions.
  void refreshKeys() {
    addItemFabKey = GlobalKey();
    newOutfitFabKey = GlobalKey();
    settingsButtonKey = GlobalKey();
  }

  // Callbacks for actions during tour
  VoidCallback? onAddItemTapped;
  VoidCallback? onNavigateToOutfits;
  VoidCallback? onGenerateOutfitTapped;
  VoidCallback? navigateToSettings;

  /// Called once after the first outfit is generated during the tour.
  /// HomeScreen uses this to show the post-WoW profile prompt.
  VoidCallback? onFirstOutfitGenerated;
  bool _hasPromptedProfile = false;

  /// Initialize the tour service
  Future<void> init() async {
    _box = await Hive.openBox(_boxName);
  }

  /// Get current tour phase
  TourPhase get currentPhase {
    final index =
        _box?.get(_phaseKey, defaultValue: TourPhase.notStarted.index) ??
        TourPhase.notStarted.index;
    if (index >= TourPhase.values.length) return TourPhase.notStarted;
    return TourPhase.values[index];
  }

  /// Set tour phase
  Future<void> setPhase(TourPhase phase) async {
    await _box?.put(_phaseKey, phase.index);
    debugPrint('Tour: Phase set to ${phase.name}');
  }

  /// Check if tour is complete
  bool get hasCompletedTour => currentPhase == TourPhase.complete;

  /// Check if tour should be shown
  bool get shouldShowTour => currentPhase != TourPhase.complete;

  /// Mark tour as complete
  Future<void> markTourComplete() async {
    await setPhase(TourPhase.complete);
  }

  /// Reset tour for replay
  Future<void> resetTour() async {
    await setPhase(TourPhase.notStarted);
  }

  /// Set the home context for tour use
  void setHomeContext(BuildContext context) {
    _homeContext = context;
  }

  /// Finish any existing tour before starting a new one
  void _finishCurrentTour() {
    try {
      _tutorialCoachMark?.finish();
    } catch (e) {
      debugPrint('Tour: Error finishing current tour: $e');
    }
    _tutorialCoachMark = null;
  }

  /// Start or continue the tour based on current phase
  void startTour(BuildContext context, {bool isReplay = false}) {
    _homeContext = context;
    _finishCurrentTour();

    if (isReplay) {
      // Reset to beginning for replay
      setPhase(TourPhase.addItems);
    }

    final phase = isReplay ? TourPhase.addItems : currentPhase;

    switch (phase) {
      case TourPhase.notStarted:
      case TourPhase.addItems:
        _showAddItemsPhase(context);
        break;
      case TourPhase.showOutfitsTab:
        _showOutfitsTabPhase(context);
        break;
      case TourPhase.generateOutfit:
        _showGenerateOutfitPhase(context);
        break;
      case TourPhase.featureOverview:
        _showFeatureOverviewPhase(context);
        break;
      case TourPhase.complete:
        // Tour already complete
        break;
    }
  }

  /// Phase 1: Add Items - Guide user to add their first item
  void _showAddItemsPhase(BuildContext context) {
    _finishCurrentTour();
    setPhase(TourPhase.addItems);

    final targets = <TargetFocus>[];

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
                title: "Let's Add Your First Item!",
                body:
                    "Tap here to add clothing items. You can take a full-body photo and our AI will detect each piece automatically!",
                buttonText: "Let's Go!",
                onAction: () {
                  controller.next();
                  // Trigger the actual add item action
                  Future.delayed(const Duration(milliseconds: 300), () {
                    onAddItemTapped?.call();
                  });
                },
                showSkip: true,
                onSkip: () {
                  _tutorialCoachMark?.finish();
                  markTourComplete();
                },
              ),
            ),
          ],
          shape: ShapeLightFocus.RRect,
          radius: 16,
        ),
      );
    }

    if (targets.isEmpty) {
      debugPrint('Tour: No targets for addItems phase');
      return;
    }

    _tutorialCoachMark = TutorialCoachMark(
      targets: targets,
      colorShadow: Colors.black,
      opacityShadow: 0.85,
      paddingFocus: 10,
      hideSkip: true, // We have custom skip
      onFinish: () {
        debugPrint('Tour: Phase 1 finished');
      },
      onClickTarget: (target) {
        debugPrint('Tour: Clicked target ${target.identify}');
        // When user taps the highlighted FAB directly, trigger the same action
        if (target.identify == 'add_item_fab') {
          Future.delayed(const Duration(milliseconds: 300), () {
            onAddItemTapped?.call();
          });
        }
      },
      onClickOverlay: (target) {
        debugPrint('Tour: Clicked overlay for ${target.identify}');
        // Same behavior when tapping overlay
        if (target.identify == 'add_item_fab') {
          Future.delayed(const Duration(milliseconds: 300), () {
            onAddItemTapped?.call();
          });
        }
      },
    );

    _tutorialCoachMark!.show(context: context);
  }

  /// Phase 2a: Show Outfits Tab - Highlight the outfits tab after items added
  void _showOutfitsTabPhase(BuildContext context) {
    _finishCurrentTour();
    setPhase(TourPhase.showOutfitsTab);

    final screenSize = MediaQuery.of(context).size;

    // Calculate position for the Outfits tab (middle tab in bottom nav)
    // Bottom nav is typically 80px high, tabs are evenly distributed
    final tabWidth = screenSize.width / 3;
    final tabX = tabWidth; // Second tab starts at 1/3 of screen width
    final tabY = screenSize.height - 80; // 80px from bottom

    final targets = <TargetFocus>[
      TargetFocus(
        identify: 'outfits_tab',
        targetPosition: TargetPosition(Size(tabWidth, 80), Offset(tabX, tabY)),
        alignSkip: Alignment.topRight,
        enableOverlayTab: true,
        contents: [
          TargetContent(
            align: ContentAlign.top,
            builder: (ctx, controller) => _buildTooltipContent(
              icon: Symbols.apparel,
              title: "Great! Now Let's Create an Outfit",
              body:
                  "Tap the Outfits tab to see outfit suggestions based on your wardrobe!",
              buttonText: "Go to Outfits",
              onAction: () {
                controller.next();
                // Navigate to outfits tab
                onNavigateToOutfits?.call();
                // Set phase and show next step after navigation
                Future.delayed(const Duration(milliseconds: 500), () {
                  if (_homeContext != null) {
                    _showGenerateOutfitPhase(_homeContext!);
                  }
                });
              },
              showSkip: true,
              onSkip: () {
                _tutorialCoachMark?.finish();
                markTourComplete();
              },
            ),
          ),
        ],
        shape: ShapeLightFocus.RRect,
        radius: 8,
      ),
    ];

    _tutorialCoachMark = TutorialCoachMark(
      targets: targets,
      colorShadow: Colors.black,
      opacityShadow: 0.85,
      paddingFocus: 10,
      hideSkip: true,
      onFinish: () {
        debugPrint('Tour: Phase 2a finished');
      },
      onClickTarget: (target) {
        debugPrint('Tour: Clicked target ${target.identify}');
        if (target.identify == 'outfits_tab') {
          // Navigate to outfits tab
          onNavigateToOutfits?.call();
          // Show next step after navigation
          Future.delayed(const Duration(milliseconds: 500), () {
            if (_homeContext != null) {
              _showGenerateOutfitPhase(_homeContext!);
            }
          });
        }
      },
      onClickOverlay: (target) {
        debugPrint('Tour: Clicked overlay for ${target.identify}');
        if (target.identify == 'outfits_tab') {
          onNavigateToOutfits?.call();
          Future.delayed(const Duration(milliseconds: 500), () {
            if (_homeContext != null) {
              _showGenerateOutfitPhase(_homeContext!);
            }
          });
        }
      },
    );

    _tutorialCoachMark!.show(context: context);
  }

  /// Phase 2b: Generate Outfit - Guide to tap New Outfit button
  void _showGenerateOutfitPhase(BuildContext context) {
    _finishCurrentTour();
    setPhase(TourPhase.generateOutfit);

    // Wait for the outfit screen to be fully rendered
    Future.delayed(const Duration(milliseconds: 300), () {
      final targets = <TargetFocus>[];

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
                builder: (ctx, controller) => _buildTooltipContent(
                  icon: Symbols.apparel,
                  title: "Generate Your First Outfit!",
                  body:
                      "Tap here to get outfit suggestions tailored to your wardrobe!",
                  buttonText: "Create Outfit",
                  onAction: () {
                    controller.next();
                    Future.delayed(const Duration(milliseconds: 300), () {
                      onGenerateOutfitTapped?.call();
                    });
                  },
                  showSkip: true,
                  onSkip: () {
                    _tutorialCoachMark?.finish();
                    markTourComplete();
                  },
                ),
              ),
            ],
            shape: ShapeLightFocus.RRect,
            radius: 16,
          ),
        );
      }

      if (targets.isEmpty) {
        debugPrint('Tour: No targets for generateOutfit phase');
        // Skip to feature overview if FAB not found
        if (_homeContext != null) {
          _showFeatureOverviewPhase(_homeContext!);
        }
        return;
      }

      _tutorialCoachMark = TutorialCoachMark(
        targets: targets,
        colorShadow: Colors.black,
        opacityShadow: 0.85,
        paddingFocus: 10,
        hideSkip: true,
        onFinish: () {
          debugPrint('Tour: Phase 2b finished');
        },
        onClickTarget: (target) {
          debugPrint('Tour: Clicked target ${target.identify}');
          if (target.identify == 'new_outfit_fab') {
            Future.delayed(const Duration(milliseconds: 300), () {
              onGenerateOutfitTapped?.call();
            });
          }
        },
        onClickOverlay: (target) {
          debugPrint('Tour: Clicked overlay for ${target.identify}');
          if (target.identify == 'new_outfit_fab') {
            Future.delayed(const Duration(milliseconds: 300), () {
              onGenerateOutfitTapped?.call();
            });
          }
        },
      );

      // ignore: use_build_context_synchronously
      _tutorialCoachMark!.show(context: context);
    });
  }

  /// Phase 3: Feature Overview - Quick static overview
  void _showFeatureOverviewPhase(BuildContext context) {
    _finishCurrentTour();
    setPhase(TourPhase.featureOverview);

    // Ensure we have a valid context
    final ctx = _homeContext ?? context;

    // Check if context is still valid
    if (ctx is! Element || !ctx.mounted) {
      debugPrint('Tour: Invalid context for feature overview, completing tour');
      markTourComplete();
      return;
    }

    Size screenSize;
    try {
      screenSize = MediaQuery.of(ctx).size;
    } catch (e) {
      debugPrint('Tour: Could not get screen size, completing tour');
      markTourComplete();
      return;
    }

    final targets = <TargetFocus>[];

    // Highlight bottom navigation area - Laundry tab (third tab)
    final tabWidth = screenSize.width / 3;
    final tabX = tabWidth * 2; // Third tab starts at 2/3 of screen width
    final tabY = screenSize.height - 80;

    targets.add(
      TargetFocus(
        identify: 'laundry_tab_overview',
        targetPosition: TargetPosition(Size(tabWidth, 80), Offset(tabX, tabY)),
        alignSkip: Alignment.topRight,
        enableOverlayTab: true,
        contents: [
          TargetContent(
            align: ContentAlign.top,
            builder: (c, controller) => _buildTooltipContent(
              icon: Icons.local_laundry_service,
              title: "Track Your Laundry",
              body:
                  "Items automatically move to the Laundry tab after wearing. Mark them as washed to return them to your wardrobe!",
              buttonText: "Next",
              onAction: () => controller.next(),
            ),
          ),
        ],
        shape: ShapeLightFocus.RRect,
        radius: 8,
      ),
    );

    // Settings button — last step with profile CTA
    if (settingsButtonKey.currentContext != null) {
      targets.add(
        TargetFocus(
          identify: 'settings_overview',
          keyTarget: settingsButtonKey,
          alignSkip: Alignment.topLeft,
          enableOverlayTab: true,
          contents: [
            TargetContent(
              align: ContentAlign.bottom,
              builder: (c, controller) => _buildTooltipContent(
                icon: Icons.person_outline,
                title: "Complete Your Profile",
                body:
                    "Add your name, age & style preferences so we can suggest better outfits. Tap Settings to edit your profile anytime.",
                buttonText: "Open Settings",
                onAction: () {
                  controller.next();
                  navigateToSettings?.call();
                },
                isLast: true,
              ),
            ),
          ],
          shape: ShapeLightFocus.Circle,
        ),
      );
    }

    if (targets.isEmpty) {
      debugPrint('Tour: No targets for featureOverview phase');
      markTourComplete();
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
        debugPrint('Tour: Phase 3 finished - Tour complete!');
        markTourComplete();
      },
      onSkip: () {
        debugPrint('Tour: Skipped');
        markTourComplete();
        return true;
      },
    );

    _tutorialCoachMark!.show(context: ctx);
  }

  /// Returns true if the wardrobe has enough variety for a valid outfit.
  /// Requires: (a top OR full-body OR ethnic item) AND a bottom, OR a full-body/ethnic item alone.
  bool _isWardrobeGenerationReady(List<ClothingItem> items) {
    if (items.length < 2) return false;
    final hasTopOrFull = items.any(
      (i) => i.category.isTop || i.category.isFullBody || i.category.isEthnic,
    );
    final hasBottom = items.any((i) => i.category.isBottom);
    // Full-body/ethnic alone qualifies as a complete outfit layer
    final hasFullBodyOrEthnic = items.any(
      (i) => i.category.isFullBody || i.category.isEthnic,
    );
    return (hasTopOrFull && hasBottom) || hasFullBodyOrEthnic;
  }

  /// Called when user completes adding items - returns to HomeScreen
  void onItemsAdded(BuildContext context, {List<ClothingItem>? wardrobeItems}) {
    if (currentPhase != TourPhase.addItems) return;
    debugPrint('Tour: Items added, checking wardrobe readiness...');
    final items = wardrobeItems ?? <ClothingItem>[];
    _homeContext = context;

    if (_isWardrobeGenerationReady(items)) {
      debugPrint('Tour: Wardrobe ready — showing outfits tab highlight');
      Future.delayed(const Duration(milliseconds: 600), () {
        if (_homeContext != null) _showOutfitsTabPhase(_homeContext!);
      });
    } else {
      debugPrint('Tour: Wardrobe not ready — showing nudge tooltip');
      Future.delayed(const Duration(milliseconds: 600), () {
        if (_homeContext != null) _showAddMoreNudge(_homeContext!, items);
      });
    }
  }

  /// Shows a tooltip nudging users to add more items for a complete outfit.
  void _showAddMoreNudge(BuildContext context, List<ClothingItem> items) {
    _finishCurrentTour();
    // Stay in addItems phase — next time they return we check again

    final hasTop = items.any(
      (i) => i.category.isTop || i.category.isFullBody || i.category.isEthnic,
    );
    final hasBottom = items.any((i) => i.category.isBottom);

    String nudgeBody;
    if (!hasTop && !hasBottom) {
      nudgeBody =
          'Add at least a top and a bottom (or a dress) to generate your first outfit!';
    } else if (!hasTop) {
      nudgeBody =
          'Great start! Now add a top — shirt, jacket, or dress — and you\'re ready to generate an outfit.';
    } else {
      nudgeBody =
          'Almost there! Add a bottom (trousers, skirt, etc.) to complete the look.';
    }

    final targets = <TargetFocus>[
      TargetFocus(
        identify: 'add_more_nudge',
        keyTarget: addItemFabKey,
        alignSkip: Alignment.topRight,
        enableOverlayTab: true,
        contents: [
          TargetContent(
            align: ContentAlign.top,
            builder: (ctx, controller) => _buildTooltipContent(
              icon: Icons.add_photo_alternate,
              title: 'Add One More Item',
              body: nudgeBody,
              buttonText: 'Add Item',
              onAction: () {
                controller.next();
                Future.delayed(const Duration(milliseconds: 300), () {
                  onAddItemTapped?.call();
                });
              },
              showSkip: true,
              onSkip: () {
                _tutorialCoachMark?.finish();
                markTourComplete();
              },
            ),
          ),
        ],
        shape: ShapeLightFocus.RRect,
        radius: 16,
      ),
    ];

    if (targets.isEmpty || addItemFabKey.currentContext == null) {
      debugPrint('Tour: Nudge FAB not found, skipping nudge');
      return;
    }

    _tutorialCoachMark = TutorialCoachMark(
      targets: targets,
      colorShadow: Colors.black,
      opacityShadow: 0.85,
      paddingFocus: 10,
      hideSkip: true,
      onFinish: () => debugPrint('Tour: Nudge finished'),
      onClickTarget: (target) {
        if (target.identify == 'add_more_nudge') {
          Future.delayed(const Duration(milliseconds: 300), () {
            onAddItemTapped?.call();
          });
        }
      },
      onClickOverlay: (target) {
        if (target.identify == 'add_more_nudge') {
          Future.delayed(const Duration(milliseconds: 300), () {
            onAddItemTapped?.call();
          });
        }
      },
    );
    _tutorialCoachMark!.show(context: context);
  }

  /// Called when user generates an outfit
  void onOutfitGenerated(BuildContext context) {
    if (currentPhase == TourPhase.generateOutfit) {
      debugPrint('Tour: Outfit generated, advancing to featureOverview phase');

      // Fire the post-WoW profile prompt once
      if (!_hasPromptedProfile) {
        _hasPromptedProfile = true;
        Future.delayed(const Duration(milliseconds: 200), () {
          onFirstOutfitGenerated?.call();
        });
      }

      // Use the stored home context, not the bottom sheet context
      Future.delayed(const Duration(milliseconds: 800), () {
        if (_homeContext != null) {
          _showFeatureOverviewPhase(_homeContext!);
        } else {
          debugPrint('Tour: No home context available, completing tour');
          markTourComplete();
        }
      });
    }
  }

  /// Build skip button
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

  /// Build tooltip content
  Widget _buildTooltipContent({
    required IconData icon,
    required String title,
    required String body,
    required String buttonText,
    required VoidCallback onAction,
    bool isLast = false,
    bool showSkip = false,
    VoidCallback? onSkip,
  }) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.accent.withValues(alpha: 0.5),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withValues(alpha: 0.2),
            blurRadius: 20,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with icon
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.2),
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

          // Action buttons
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (showSkip && onSkip != null)
                GestureDetector(
                  onTap: onSkip,
                  child: Text(
                    'Skip Tour',
                    style: AppTypography.labelMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                )
              else
                const SizedBox(),

              GestureDetector(
                onTap: onAction,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        buttonText,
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
    _homeContext = null;
  }
}
