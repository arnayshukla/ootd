import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:introduction_screen/introduction_screen.dart';
import '../../../core/theme/app_theme.dart';

class AppTourScreen extends StatelessWidget {
  const AppTourScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return IntroductionScreen(
      pages: [
        // Page 1: Welcome
        PageViewModel(
          title: "Welcome to OOTD!",
          body:
              "Your digital wardrobe assistant. Organize your clothes, get smart outfit suggestions, and never forget what you own.",
          image: _buildImage(icon: Icons.checkroom, color: AppColors.accent),
          decoration: _pageDecoration(),
        ),

        // Page 2: Capture Wardrobe
        PageViewModel(
          title: "Capture Your Wardrobe",
          body:
              "Take photos of individual items or full-body outfits. Our AI automatically detects and categorizes everything.",
          image: _buildImage(icon: Icons.camera_alt, color: AppColors.accent),
          decoration: _pageDecoration(),
        ),

        // Page 3: AI Detection
        PageViewModel(
          title: "Smart Detection",
          body:
              "Advanced ML technology identifies clothing type, color, material, and style. Just snap and save!",
          image: _buildImage(icon: Icons.psychology, color: AppColors.accent),
          decoration: _pageDecoration(),
        ),

        // Page 4: Outfit Generation
        PageViewModel(
          title: "Get Outfit Suggestions",
          body:
              "AI creates complete outfits from your wardrobe based on occasion, weather, and your style preferences.",
          image: _buildImage(
            icon: Symbols.apparel,
            color: AppColors.accent,
          ),
          decoration: _pageDecoration(),
        ),

        // Page 5: Laundry Tracking
        PageViewModel(
          title: "Track Laundry",
          body:
              "Never forget to wash your favorites! Automatic wear counting and laundry reminders keep your wardrobe fresh.",
          image: _buildImage(
            icon: Icons.local_laundry_service,
            color: AppColors.accent,
          ),
          decoration: _pageDecoration(),
        ),
      ],
      onDone: () => Navigator.of(context).pop(true),
      onSkip: () => Navigator.of(context).pop(true),
      showSkipButton: true,
      skip: Text(
        'Skip',
        style: AppTypography.bodyLarge.copyWith(color: AppColors.textSecondary),
      ),
      next: Icon(Icons.arrow_forward, color: AppColors.accent),
      done: Text(
        'Get Started',
        style: AppTypography.bodyLarge.copyWith(
          color: AppColors.accent,
          fontWeight: FontWeight.w600,
        ),
      ),
      dotsDecorator: DotsDecorator(
        size: const Size.square(10.0),
        activeSize: const Size(20.0, 10.0),
        activeColor: AppColors.accent,
        color: AppColors.surfaceBorder,
        spacing: const EdgeInsets.symmetric(horizontal: 3.0),
        activeShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(25.0),
        ),
      ),
      globalBackgroundColor: AppColors.background,
      curve: Curves.easeInOut,
      controlsMargin: const EdgeInsets.all(16),
      controlsPadding: const EdgeInsets.fromLTRB(8.0, 4.0, 8.0, 4.0),
    );
  }

  PageDecoration _pageDecoration() {
    return PageDecoration(
      titleTextStyle: AppTypography.headlineMedium.copyWith(
        color: AppColors.textPrimary,
        fontWeight: FontWeight.bold,
      ),
      bodyTextStyle: AppTypography.bodyLarge.copyWith(
        color: AppColors.textSecondary,
      ),
      imagePadding: const EdgeInsets.only(top: 80, bottom: 40),
      pageColor: AppColors.background,
      bodyPadding: const EdgeInsets.symmetric(horizontal: 24),
      titlePadding: const EdgeInsets.only(bottom: 16),
    );
  }

  Widget _buildImage({required IconData icon, required Color color}) {
    return Container(
      width: 200,
      height: 200,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 100, color: color),
    );
  }
}
