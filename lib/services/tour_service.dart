import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:tutorial_coach_mark/tutorial_coach_mark.dart';
import '../core/theme/app_theme.dart';
import '../features/wardrobe/screens/profile_edit_screen.dart';
import '../models/user_profile.dart';
import 'database_service.dart';

/// Identifies each contextual tip — fully independent, no chaining.
enum AppTip { addFirstItem, createOutfit, laundryTracking, completeProfile }

extension AppTipKey on AppTip {
  String get _hiveKey => 'tip_seen_$name';
}

/// Lightweight contextual tip service.
///
/// Each screen calls [showTipIfNeeded] in a post-frame callback with its own
/// [GlobalKey] target. Tips fire once, are stored in Hive, and are fully
/// independent — no phase dependencies or callback chains.
class TourService {
  static final TourService instance = TourService._();
  TourService._();

  static const String _boxName = 'tour_settings';
  Box? _box;
  TutorialCoachMark? _activeTip;

  // GlobalKeys for tip targets — managed here so screens can fire tips centrally.
  GlobalKey addItemFabKey = GlobalKey();
  GlobalKey createOutfitFabKey = GlobalKey();
  GlobalKey settingsIconKey = GlobalKey(); // completeProfile tip targets this

  /// Must be called in HomeScreen.initState() so keys are fresh per instance.
  void refreshKeys() {
    addItemFabKey = GlobalKey();
    createOutfitFabKey = GlobalKey();
    settingsIconKey = GlobalKey();
  }

  // ─── Init ─────────────────────────────────────────────────────────────────

  Future<void> init() async {
    _box = await Hive.openBox(_boxName);
  }

  // ─── Public API ───────────────────────────────────────────────────────────

  bool hasSeen(AppTip tip) =>
      _box?.get(tip._hiveKey, defaultValue: false) == true;

  Future<void> markTipSeen(AppTip tip) async {
    await _box?.put(tip._hiveKey, true);
  }

  Future<void> resetAllTips() async {
    for (final tip in AppTip.values) {
      await _box?.delete(tip._hiveKey);
    }
  }

  /// Show [tip] if it hasn't been seen yet and [condition] (if provided) is true.
  ///
  /// [targetKey] — GlobalKey on the widget to spotlight. Pass null to use a
  /// position-based target (caller provides [targetPosition] instead).
  void showTipIfNeeded(
    AppTip tip,
    BuildContext context, {
    GlobalKey? targetKey,
    TargetPosition? targetPosition,
    bool Function()? condition,
  }) {
    if (hasSeen(tip)) return;
    if (condition != null && !condition()) return;
    if (targetKey != null && targetKey.currentContext == null) return;
    if (targetKey == null && targetPosition == null) return;

    _dismissActive();

    final content = _tipContent(tip, context);
    bool actionTapped =
        false; // set true when CTA tapped; navigation fires in onFinish

    final target = TargetFocus(
      identify: tip.name,
      keyTarget: targetKey,
      targetPosition: targetPosition,
      alignSkip: Alignment.topRight,
      enableOverlayTab: true,
      shape: targetKey != null ? ShapeLightFocus.RRect : ShapeLightFocus.RRect,
      radius: 12,
      contents: [
        TargetContent(
          align: content.align,
          builder: (ctx, controller) => _buildTooltipContent(
            context: ctx,
            icon: content.icon,
            title: content.title,
            body: content.body,
            buttonText: content.buttonText,
            onAction: () {
              actionTapped = true;
              controller.next();
            },
            isLast: true,
            showSkip: false,
          ),
        ),
      ],
    );

    _activeTip = TutorialCoachMark(
      targets: [target],
      colorShadow: Colors.black,
      opacityShadow: 0.72,
      paddingFocus: 10,
      hideSkip: false,
      skipWidget: _buildSkipButton(context),
      onFinish: () {
        markTipSeen(tip);
        debugPrint('TourService: onFinish fired, actionTapped=$actionTapped');
        if (actionTapped) {
          Future.microtask(() {
            debugPrint('TourService: microtask firing content.onAction');
            content.onAction?.call();
          });
        }
      },
      onSkip: () {
        markTipSeen(tip);
        return true;
      },
    )..show(context: context);
  }

  void _dismissActive() {
    try {
      _activeTip?.finish();
    } catch (_) {}
    _activeTip = null;
  }

  // ─── Tip content definitions ──────────────────────────────────────────────

  _TipContent _tipContent(AppTip tip, BuildContext context) {
    switch (tip) {
      case AppTip.addFirstItem:
        return _TipContent(
          icon: Icons.add_photo_alternate,
          title: 'Build Your Wardrobe',
          body:
              'Tap here to add your first clothing item — snap a photo and our AI will detect and catalogue it automatically.',
          buttonText: 'Got it',
          align: ContentAlign.top,
        );

      case AppTip.createOutfit:
        return _TipContent(
          icon: Symbols.apparel,
          title: 'Create Your First Outfit',
          body:
              'Tap here to get AI-powered outfit suggestions built from your wardrobe.',
          buttonText: 'Got it',
          align: ContentAlign.top,
        );

      case AppTip.laundryTracking:
        return _TipContent(
          icon: Icons.local_laundry_service,
          title: 'Laundry Tracker',
          body:
              'Items move here automatically after you wear them. Swipe or tap ✓ to mark as washed and return them to your wardrobe.',
          buttonText: 'Got it',
          align: ContentAlign.top,
        );

      case AppTip.completeProfile:
        return _TipContent(
          icon: Icons.edit_outlined,
          title: 'Complete Your Profile',
          body:
              'Add your name, age & measurements — we use them to suggest outfits that actually fit your style.',
          buttonText: 'Edit Profile',
          align: ContentAlign
              .bottom, // tooltip appears below spotlight = center screen
          onAction: () async {
            final navContext = context;
            debugPrint(
              'TourService: onAction called, mounted=${navContext.mounted}',
            );
            var profile = await DatabaseService.getUserProfile();
            debugPrint(
              'TourService: profile fetched, mounted=${navContext.mounted}',
            );
            if (!navContext.mounted) return;
            if (profile == null) {
              profile = UserProfile(
                name: '',
                age: 0,
                height: 0,
                weight: 0,
                onboardingComplete: true,
              );
              await DatabaseService.saveUserProfile(profile);
            }
            debugPrint('TourService: about to push ProfileEditScreen');
            if (!navContext.mounted) return;
            await Navigator.of(navContext).push(
              MaterialPageRoute(
                builder: (_) => ProfileEditScreen(currentProfile: profile!),
              ),
            );
          },
        );
    }
  }

  // ─── UI helpers (unchanged from original) ─────────────────────────────────

  Widget _buildTooltipContent({
    required BuildContext context,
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
      padding: const EdgeInsets.all(20),
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.colors.surfaceBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: context.accentColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: context.accentColor, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(title, style: AppTypography.titleLarge)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            body,
            style: AppTypography.bodyMedium.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: showSkip
                ? MainAxisAlignment.spaceBetween
                : MainAxisAlignment.end,
            children: [
              if (showSkip && onSkip != null)
                TextButton(
                  onPressed: onSkip,
                  child: Text(
                    'Skip',
                    style: AppTypography.labelLarge.copyWith(
                      color: context.colors.textSecondary,
                    ),
                  ),
                ),
              ElevatedButton(
                onPressed: onAction,
                style: ElevatedButton.styleFrom(
                  backgroundColor: context.accentColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                ),
                child: Text(buttonText, style: AppTypography.labelLarge),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSkipButton(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      child: Container(
        margin: const EdgeInsets.only(left: 16),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: context.colors.surfaceBorder),
        ),
        child: Text(
          'Dismiss',
          style: AppTypography.bodyMedium.copyWith(
            color: context.colors.textSecondary,
          ),
        ),
      ),
    );
  }
}

/// Internal content descriptor for a tip.
class _TipContent {
  final IconData icon;
  final String title;
  final String body;
  final String buttonText;
  final ContentAlign align;
  final Future<void> Function()? onAction;

  const _TipContent({
    required this.icon,
    required this.title,
    required this.body,
    required this.buttonText,
    required this.align,
    this.onAction,
  });
}
