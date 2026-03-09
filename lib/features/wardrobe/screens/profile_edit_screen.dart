import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../core/config/api_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/user_profile.dart';
import '../../../services/database_service.dart';
import '../../../services/sync_service.dart';

class ProfileEditScreen extends StatefulWidget {
  final UserProfile currentProfile;

  const ProfileEditScreen({super.key, required this.currentProfile});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final _slide1FormKey = GlobalKey<FormState>();
  final _pageController = PageController();
  int _currentPage = 0;

  // ─── Slide 1: Identity ───────────────────────────────────────────────────
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _emailFocusNode = FocusNode();
  final _otpController = TextEditingController();
  bool _isSendingOtp = false;
  bool _otpSent = false;
  bool _isVerifyingOtp = false;
  bool _emailVerified = false;
  String? _otpError;

  Timer? _expiryTimer;
  int _secondsToExpiry = 300; // 5 minutes

  Timer? _resendTimer;
  int _secondsToResend = 0; // 30 seconds cooldown
  int _resendCount = 0;
  final int _maxResends = 3;
  String? _lastOtpEmail;

  // ─── Slide 2: Body & Style ────────────────────────────────────────────────
  final _ageController = TextEditingController();
  final _heightCmController = TextEditingController();
  final _feetController = TextEditingController();
  final _inchesController = TextEditingController();
  final _weightController = TextEditingController();
  Gender? _selectedGender;
  HeightUnit _selectedHeightUnit = HeightUnit.cm;

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();

    // Pre-fill Slide 1
    _nameController.text = widget.currentProfile.name;
    final existingEmail = SyncService.recoveryEmail ?? '';
    _emailController.text = existingEmail;
    if (existingEmail.isNotEmpty) {
      _emailVerified = true; // Already verified in a previous session
    }

    // Trigger OTP send whenever the email field loses focus
    _emailFocusNode.addListener(() {
      if (!_emailFocusNode.hasFocus) {
        _sendOtp();
      }
    });

    // Pre-fill Slide 2
    _ageController.text = widget.currentProfile.age > 0
        ? widget.currentProfile.age.toString()
        : '';
    _weightController.text = widget.currentProfile.weight > 0
        ? widget.currentProfile.weight.toString()
        : '';
    _selectedGender = widget.currentProfile.gender;
    _selectedHeightUnit = widget.currentProfile.heightUnit;

    if (widget.currentProfile.height > 0) {
      if (_selectedHeightUnit == HeightUnit.cm) {
        _heightCmController.text = widget.currentProfile.height
            .round()
            .toString();
      } else {
        final totalInches = widget.currentProfile.height / 2.54;
        final feet = (totalInches / 12).floor();
        final inches = (totalInches % 12).round();
        _feetController.text = feet.toString();
        _inchesController.text = inches.toString();
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    _emailFocusNode.dispose();
    _emailController.dispose();
    _otpController.dispose();
    _ageController.dispose();
    _heightCmController.dispose();
    _feetController.dispose();
    _inchesController.dispose();
    _weightController.dispose();
    _expiryTimer?.cancel();
    _resendTimer?.cancel();
    super.dispose();
  }

  // ─── OTP helpers ─────────────────────────────────────────────────────────

  void _startExpiryTimer() {
    _secondsToExpiry = 300;
    _expiryTimer?.cancel();
    _expiryTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_secondsToExpiry > 0) {
        setState(() => _secondsToExpiry--);
      } else {
        _resetOtpState('Code expired. Please send a new code.');
      }
    });
  }

  void _startResendCooldownTimer() {
    _secondsToResend = 30;
    _resendTimer?.cancel();
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_secondsToResend > 0) {
        setState(() => _secondsToResend--);
      } else {
        timer.cancel();
      }
    });
  }

  void _resetOtpState(String errorMessage) {
    _expiryTimer?.cancel();
    _resendTimer?.cancel();
    setState(() {
      _otpSent = false;
      _otpController.clear();
      _otpError = errorMessage;
      _secondsToResend = 0;
      _lastOtpEmail = null;
    });
  }

  String _formatTime(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  Future<void> _sendOtp({bool isResend = false}) async {
    final email = _emailController.text.trim();
    if (email.isEmpty ||
        !email.contains('@') ||
        _emailVerified ||
        _isSendingOtp) {
      return;
    }

    if (!isResend && _otpSent && _lastOtpEmail == email) {
      // Prevent automatic resends (e.g., from onFocus loss) if already sent
      return;
    }

    if (isResend && _resendCount >= _maxResends) {
      setState(() => _otpError = 'Maximum resend limit reached.');
      return;
    }

    setState(() {
      _isSendingOtp = true;
      _otpError = null;
      if (!isResend) {
        _otpSent = false;
        _resendCount = 0;
      }
    });

    final success = await SyncService.sendOtp(email, purpose: 'set_email');
    if (!mounted) return;

    setState(() {
      _isSendingOtp = false;
      if (success) {
        _otpSent = true;
        _lastOtpEmail = email;
        if (isResend) _resendCount++;
        _startExpiryTimer();
        _startResendCooldownTimer();
      } else {
        _otpError = 'Failed to send code — check your email address.';
      }
    });
  }

  Future<void> _verifyOtp() async {
    final email = _emailController.text.trim();
    final otp = _otpController.text.trim();
    if (otp.length != 6) {
      setState(() => _otpError = 'Enter the 6-digit code');
      return;
    }

    setState(() {
      _isVerifyingOtp = true;
      _otpError = null;
    });

    final result = await SyncService.verifyOtp(
      email,
      otp,
      purpose: 'set_email',
    );
    if (!mounted) return;
    setState(() => _isVerifyingOtp = false);

    if (result != null && result['success'] == true) {
      await SyncService.setRecoveryEmail(email);
      if (!mounted) return;
      _expiryTimer?.cancel();
      _resendTimer?.cancel();
      setState(() {
        _emailVerified = true;
        _otpSent = false;
        _otpController.clear();
        _otpError = null;
      });
    } else {
      final code = result?['code'] as String?;
      if (code == 'OTP_MAX_ATTEMPTS') {
        setState(() {
          _otpError = 'Too many attempts. Resend to get a new code.';
          _otpSent = false;
        });
      } else {
        final remaining = result?['attemptsRemaining'] as int?;
        setState(() {
          _otpError = remaining != null
              ? 'Invalid code. $remaining attempts remaining.'
              : 'Invalid code. Please try again.';
        });
      }
    }
  }

  // ─── Navigation / Save ───────────────────────────────────────────────────

  Future<void> _nextSlide() async {
    if (!_slide1FormKey.currentState!.validate()) return;

    // If email is filled but not verified → send OTP and block navigation
    final email = _emailController.text.trim();
    if (email.isNotEmpty && !_emailVerified) {
      // Dismiss keyboard so focus change fires before we send
      FocusScope.of(context).unfocus();
      // Always trigger a fresh OTP send (covers tap-Next-directly case)
      await _sendOtp();
      setState(() {
        _otpError = _otpSent
            ? null // OTP sent — row already showing
            : _otpError ??
                  'Please verify your email to continue, or clear it to skip.';
      });
      return; // Block navigation until email verified
    }

    setState(() => _isLoading = true);
    try {
      // Save name immediately so it persists even if user skips Slide 2
      final updated = widget.currentProfile.copyWith(
        name: _nameController.text.trim(),
        onboardingComplete: true,
      );
      await DatabaseService.saveUserProfile(updated);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }

    _pageController.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  Future<void> _saveProfile() async {
    setState(() => _isLoading = true);
    try {
      double? heightInCm;
      if (_heightCmController.text.isNotEmpty ||
          _feetController.text.isNotEmpty) {
        if (_selectedHeightUnit == HeightUnit.cm) {
          heightInCm = double.tryParse(_heightCmController.text);
        } else {
          final feet = int.tryParse(_feetController.text) ?? 0;
          final inches = int.tryParse(_inchesController.text) ?? 0;
          heightInCm = (feet * 12 + inches) * 2.54;
        }
      }

      final updated = widget.currentProfile.copyWith(
        name: _nameController.text.trim(),
        age: int.tryParse(_ageController.text) ?? widget.currentProfile.age,
        height: heightInCm ?? widget.currentProfile.height,
        weight:
            double.tryParse(_weightController.text) ??
            widget.currentProfile.weight,
        genderIndex: _selectedGender?.index,
        heightUnitIndex: _selectedHeightUnit.index,
        onboardingComplete: true,
      );

      await DatabaseService.saveUserProfile(updated);

      if (mounted) {
        context.showSnackBarNow(
          const SnackBar(
            content: Text('Profile saved!'),
            backgroundColor: AppColors.success,
            duration: Duration(seconds: 2),
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        context.showSnackBarNow(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _toggleHeightUnit() {
    setState(() {
      if (_selectedHeightUnit == HeightUnit.cm) {
        final cm = double.tryParse(_heightCmController.text);
        if (cm != null) {
          final totalInches = cm / 2.54;
          final feet = (totalInches / 12).floor();
          final inches = (totalInches % 12).round();
          _feetController.text = feet.toString();
          _inchesController.text = inches.toString();
        }
        _selectedHeightUnit = HeightUnit.feetInches;
      } else {
        final feet = int.tryParse(_feetController.text) ?? 0;
        final inches = int.tryParse(_inchesController.text) ?? 0;
        _heightCmController.text = ((feet * 12 + inches) * 2.54)
            .round()
            .toString();
        _selectedHeightUnit = HeightUnit.cm;
      }
    });
  }

  // ─── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_currentPage == 0 ? 'Your Profile' : 'Body & Style'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () {
            if (_currentPage > 0) {
              _pageController.previousPage(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeInOut,
              );
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
      ),
      body: Column(
        children: [
          _buildSlideIndicator(),
          Expanded(
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              onPageChanged: (p) => setState(() => _currentPage = p),
              children: [_buildSlide1(), _buildSlide2()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSlideIndicator() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(2, (i) {
          final active = i == _currentPage;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: active ? 24 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: active
                  ? context.accentColor
                  : context.colors.surfaceBorder,
              borderRadius: BorderRadius.circular(4),
            ),
          );
        }),
      ),
    );
  }

  // ─── Slide 1: Name + Email ────────────────────────────────────────────────

  Widget _buildSlide1() {
    final apiConfigured = ApiConfig.isConfigured;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        child: Form(
          key: _slide1FormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'What should we call you?',
                style: AppTypography.headlineLarge,
              ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.1, end: 0),
              const SizedBox(height: 4),
              Text(
                'Your name personalises your app experience',
                style: AppTypography.bodyMedium.copyWith(
                  color: context.colors.textSecondary,
                ),
              ).animate().fadeIn(delay: 50.ms, duration: 300.ms),

              const SizedBox(height: 32),

              // ── Name ──────────────────────────────────────────────────────
              _buildInputField(
                    controller: _nameController,
                    label: 'Name',
                    hint: 'What should we call you?',
                    icon: Icons.person_outline_rounded,
                    keyboardType: TextInputType.name,
                    textCapitalization: TextCapitalization.words,
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Please enter your name'
                        : null,
                  )
                  .animate()
                  .fadeIn(delay: 100.ms, duration: 300.ms)
                  .slideX(begin: -0.1, end: 0),

              // ── Email (only if backend configured) ────────────────────────
              if (apiConfigured) ...[
                const SizedBox(height: 28),
                _buildEmailSection(),
              ],

              const SizedBox(height: 40),

              // ── Next button ───────────────────────────────────────────────
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _nextSlide,
                  child: _isLoading
                      ? SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: context.colors.textPrimary,
                          ),
                        )
                      : const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('Next'),
                            SizedBox(width: 8),
                            Icon(Icons.arrow_forward_rounded, size: 20),
                          ],
                        ),
                ),
              ).animate().fadeIn(delay: 200.ms, duration: 300.ms),

              const SizedBox(height: 12),

              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Skip for now',
                    style: AppTypography.labelLarge.copyWith(
                      color: context.colors.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmailSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Email', style: AppTypography.labelLarge),
        const SizedBox(height: 4),
        Text(
          'This email can be used to recover your wardrobe and outfits if you change devices.',
          style: AppTypography.bodySmall.copyWith(
            color: context.colors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),

        // ── Email field ────────────────────────────────────────────────────
        TextFormField(
          controller: _emailController,
          focusNode: _emailFocusNode,
          keyboardType: TextInputType.emailAddress,
          enabled: !_emailVerified,
          style: AppTypography.bodyLarge,
          decoration: InputDecoration(
            hintText: 'your@email.com',
            prefixIcon: Icon(
              Icons.email_outlined,
              color: context.colors.textTertiary,
            ),
            suffixIcon: _emailVerified
                ? const Icon(
                    Icons.verified_rounded,
                    color: AppColors.success,
                    size: 22,
                  )
                : _isSendingOtp
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : null,
          ),
          onFieldSubmitted: (_) => _sendOtp(),
        ),

        // ── OTP row (slides in after send) ────────────────────────────────
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          child: _otpSent
              ? Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              'Enter the 6-digit code sent to ${_emailController.text.trim()}',
                              style: AppTypography.bodySmall.copyWith(
                                color: context.colors.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _formatTime(_secondsToExpiry),
                            style: AppTypography.bodySmall.copyWith(
                              color: _secondsToExpiry < 60
                                  ? AppColors.error
                                  : context.colors.textTertiary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _otpController,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              autofocus: true,
                              textAlign: TextAlign.center,
                              style: AppTypography.titleLarge,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration: const InputDecoration(
                                hintText: '──────',
                                counterText: '',
                              ),
                              onFieldSubmitted: (_) => _verifyOtp(),
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            height: 52,
                            child: ElevatedButton(
                              onPressed: _isVerifyingOtp ? null : _verifyOtp,
                              child: _isVerifyingOtp
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Text('Verify'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      TextButton(
                        onPressed:
                            (_isSendingOtp ||
                                _secondsToResend > 0 ||
                                _resendCount >= _maxResends)
                            ? null
                            : () => _sendOtp(isResend: true),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          _resendCount >= _maxResends
                              ? 'Limit reached'
                              : _secondsToResend > 0
                              ? 'Resend code in ${_formatTime(_secondsToResend)}'
                              : 'Resend code',
                          style: AppTypography.bodySmall.copyWith(
                            color:
                                (_isSendingOtp ||
                                    _secondsToResend > 0 ||
                                    _resendCount >= _maxResends)
                                ? context.colors.textTertiary
                                : context.accentColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),

        // ── OTP error ─────────────────────────────────────────────────────
        if (_otpError != null) ...[
          const SizedBox(height: 6),
          Text(
            _otpError!,
            style: AppTypography.bodySmall.copyWith(color: AppColors.error),
          ),
        ],

        // ── Already verified label ─────────────────────────────────────────
        if (_emailVerified) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.check_circle_outline,
                color: AppColors.success,
                size: 16,
              ),
              const SizedBox(width: 4),
              Text(
                'Email verified — wardrobe recovery active',
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.success,
                ),
              ),
            ],
          ),
          TextButton(
            onPressed: () async {
              await SyncService.setRecoveryEmail(null);
              setState(() {
                _emailVerified = false;
                _emailController.clear();
                _otpSent = false;
                _otpController.clear();
              });
            },
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Remove email',
              style: AppTypography.bodySmall.copyWith(
                color: context.colors.textSecondary,
              ),
            ),
          ),
        ],
      ],
    ).animate().fadeIn(delay: 150.ms, duration: 300.ms).slideX(begin: -0.1, end: 0);
  }

  // ─── Slide 2: Body & Style ────────────────────────────────────────────────

  Widget _buildSlide2() {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Style Details',
              style: AppTypography.headlineLarge,
            ).animate().fadeIn(duration: 300.ms),
            const SizedBox(height: 4),
            Text(
              'All optional — the more you share, the better your outfit suggestions',
              style: AppTypography.bodyMedium.copyWith(
                color: context.colors.textSecondary,
              ),
            ).animate().fadeIn(delay: 50.ms, duration: 300.ms),

            const SizedBox(height: 32),

            // Age
            _buildInputField(
              controller: _ageController,
              label: 'Age',
              hint: 'Your age · helps match your style era',
              icon: Icons.cake_outlined,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            ).animate().fadeIn(delay: 100.ms).slideX(begin: -0.1, end: 0),

            const SizedBox(height: 20),

            // Gender
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDropdownField(
                  label: 'Gender',
                  hint: 'Select',
                  value: _selectedGender?.label,
                  items: Gender.values.map((g) => g.label).toList(),
                  onChanged: (value) {
                    setState(() {
                      if (value != null) {
                        _selectedGender = Gender.values.firstWhere(
                          (g) => g.label == value,
                        );
                      }
                    });
                  },
                ),
                const SizedBox(height: 4),
                Text(
                  'Tailors fit and style suggestions to your preferences',
                  style: AppTypography.bodySmall.copyWith(
                    color: context.colors.textSecondary,
                  ),
                ),
              ],
            ).animate().fadeIn(delay: 150.ms).slideX(begin: -0.1, end: 0),

            const SizedBox(height: 20),

            // Height
            Row(
              children: [
                if (_selectedHeightUnit == HeightUnit.cm)
                  Expanded(
                    child: _buildInputField(
                      controller: _heightCmController,
                      label: 'Height',
                      hint: 'cm',
                      icon: Icons.height_rounded,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: false,
                      ),
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    ),
                  )
                else ...[
                  Expanded(
                    flex: 2,
                    child: _buildInputField(
                      controller: _feetController,
                      label: 'Height',
                      hint: 'feet',
                      icon: Icons.height_rounded,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: _buildInputField(
                      controller: _inchesController,
                      label:
                          '\u00A0', // non-breaking space keeps label height aligned with feet field
                      hint: 'in',
                      icon: Icons.straighten,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    ),
                  ),
                ],
                const SizedBox(width: 12),
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: ToggleButtons(
                    isSelected: [
                      _selectedHeightUnit == HeightUnit.cm,
                      _selectedHeightUnit == HeightUnit.feetInches,
                    ],
                    onPressed: (_) => _toggleHeightUnit(),
                    borderRadius: BorderRadius.circular(8),
                    selectedColor: context.colors.textPrimary,
                    fillColor: context.accentColor,
                    color: context.colors.textSecondary,
                    borderColor: context.colors.surfaceBorder,
                    selectedBorderColor: context.accentColor,
                    constraints: const BoxConstraints(
                      minWidth: 35,
                      minHeight: 40,
                    ),
                    children: const [
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 8,
                        ),
                        child: Text(
                          'cm',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 8,
                        ),
                        child: Text(
                          'ft',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ).animate().fadeIn(delay: 200.ms).slideX(begin: -0.1, end: 0),

            const SizedBox(height: 20),

            // Weight
            _buildInputField(
              controller: _weightController,
              label: 'Weight',
              hint: 'kg',
              icon: Icons.monitor_weight_outlined,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,1}')),
              ],
            ).animate().fadeIn(delay: 250.ms).slideX(begin: -0.1, end: 0),

            const SizedBox(height: 8),

            // BMI nudge
            Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 14,
                  color: context.accentColor,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Height & weight help us calculate your BMI for smarter size and outfit recommendations.',
                    style: AppTypography.bodySmall.copyWith(
                      color: context.colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ).animate().fadeIn(delay: 280.ms),

            const SizedBox(height: 20),

            // Privacy note
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.colors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.colors.surfaceBorder),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.shield_outlined,
                    color: context.accentColor,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Stored on your device only. Used locally to personalise outfit suggestions.',
                      style: AppTypography.bodySmall.copyWith(
                        color: context.colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(delay: 300.ms),

            const SizedBox(height: 40),

            // Save button
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _saveProfile,
                child: _isLoading
                    ? SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: context.colors.textPrimary,
                        ),
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Save Profile'),
                          SizedBox(width: 8),
                          Icon(Icons.check_rounded, size: 20),
                        ],
                      ),
              ),
            ).animate().fadeIn(delay: 350.ms),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'Skip for now',
                  style: AppTypography.labelLarge.copyWith(
                    color: context.colors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── Shared field builders ────────────────────────────────────────────────

  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty) ...[
          Text(label, style: AppTypography.labelLarge),
          const SizedBox(height: 8),
        ],
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          inputFormatters: inputFormatters,
          validator: validator,
          style: AppTypography.bodyLarge,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, color: context.colors.textTertiary),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownField({
    required String label,
    required String hint,
    String? value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.labelLarge),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          // ignore: deprecated_member_use
          value: value,
          hint: Text(
            hint,
            style: AppTypography.bodyLarge.copyWith(
              color: context.colors.textTertiary,
            ),
          ),
          items: items.map((item) {
            return DropdownMenuItem(
              value: item,
              child: Text(
                item,
                style: AppTypography.bodyLarge.copyWith(
                  color: context.colors.textPrimary,
                ),
              ),
            );
          }).toList(),
          onChanged: onChanged,
          decoration: InputDecoration(
            prefixIcon: Icon(
              Icons.wc_rounded,
              color: context.colors.textTertiary,
            ),
          ),
          style: AppTypography.bodyLarge.copyWith(
            color: context.colors.textPrimary,
          ),
          dropdownColor: context.colors.surface,
        ),
      ],
    );
  }
}
