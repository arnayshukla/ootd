import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/user_profile.dart';
import '../../../services/analytics_service.dart';
import '../../../services/database_service.dart';
import '../../wardrobe/screens/home_screen.dart';

class ProfileSetupScreen extends ConsumerStatefulWidget {
  /// When true, the screen is rendered inside a modal bottom sheet.
  /// Save dismisses the sheet; Skip dismisses without saving.
  /// When false (default), Save navigates to HomeScreen.
  final bool isModal;

  const ProfileSetupScreen({super.key, this.isModal = false});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  final _heightCmController = TextEditingController();
  final _feetController = TextEditingController();
  final _inchesController = TextEditingController();
  final _weightController = TextEditingController();

  Gender? _selectedGender;
  HeightUnit _selectedHeightUnit = HeightUnit.cm;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    _heightCmController.dispose();
    _feetController.dispose();
    _inchesController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  void _toggleHeightUnit() {
    setState(() {
      if (_selectedHeightUnit == HeightUnit.cm) {
        // Convert cm to feet + inches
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
        // Convert feet + inches to cm
        final feet = int.tryParse(_feetController.text) ?? 0;
        final inches = int.tryParse(_inchesController.text) ?? 0;
        final totalCm = (feet * 12 + inches) * 2.54;
        _heightCmController.text = totalCm.round().toString();
        _selectedHeightUnit = HeightUnit.cm;
      }
    });
  }

  Future<void> _saveAndContinue() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      // Calculate height in cm from appropriate controllers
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

      final weight = double.tryParse(_weightController.text);

      final profile = UserProfile(
        name: _nameController.text.trim(),
        age: int.tryParse(_ageController.text) ?? 0,
        height: heightInCm ?? 0,
        weight: weight ?? 0,
        onboardingComplete: true,
        genderIndex: _selectedGender?.index,
        heightUnitIndex: _selectedHeightUnit.index,
      );

      await DatabaseService.saveUserProfile(profile);
      await AnalyticsService.trackProfileSetupCompleted(
        gender: _selectedGender?.label,
      );

      if (mounted) {
        if (widget.isModal) {
          Navigator.of(context).pop();
        } else {
          Navigator.of(context).pushAndRemoveUntil(
            PageRouteBuilder(
              pageBuilder: (context, animation, secondaryAnimation) =>
                  const HomeScreen(),
              transitionsBuilder:
                  (context, animation, secondaryAnimation, child) {
                    return FadeTransition(opacity: animation, child: child);
                  },
              transitionDuration: const Duration(milliseconds: 400),
            ),
            (route) => false,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        context.showSnackBarNow(
          SnackBar(
            content: Text('Error saving profile: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.isModal
          ? AppBar(
              title: const Text('Tell Us About You'),
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Skip',
                    style: AppTypography.labelLarge.copyWith(
                      color: context.colors.textSecondary,
                    ),
                  ),
                ),
              ],
            )
          : AppBar(
              title: const Text('About You'),
              leading: const SizedBox.shrink(),
            ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Text(
                  "Let's get to know you",
                  style: AppTypography.headlineLarge,
                ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.2, end: 0),

                const SizedBox(height: 8),

                Text(
                  'This helps us provide better outfit suggestions',
                  style: AppTypography.bodyMedium,
                ).animate().fadeIn(delay: 100.ms, duration: 400.ms),

                const SizedBox(height: 40),

                // Name Field
                _buildInputField(
                      controller: _nameController,
                      label: 'Name',
                      hint: 'What should we call you?',
                      icon: Icons.person_outline_rounded,
                      keyboardType: TextInputType.name,
                      textCapitalization: TextCapitalization.words,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter your name';
                        }
                        return null;
                      },
                    )
                    .animate()
                    .fadeIn(delay: 200.ms, duration: 400.ms)
                    .slideX(begin: -0.1, end: 0),

                const SizedBox(height: 20),

                // Age Field
                _buildInputField(
                      controller: _ageController,
                      label: 'Age',
                      hint: 'Your age',
                      icon: Icons.cake_outlined,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please enter your age';
                        }
                        final age = int.tryParse(value);
                        if (age == null || age < 13 || age > 120) {
                          return 'Please enter a valid age';
                        }
                        return null;
                      },
                    )
                    .animate()
                    .fadeIn(delay: 300.ms, duration: 400.ms)
                    .slideX(begin: -0.1, end: 0),

                const SizedBox(height: 20),

                // Gender Dropdown
                _buildDropdownField(
                      label: 'Gender (Optional)',
                      hint: 'Select gender',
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
                    )
                    .animate()
                    .fadeIn(delay: 400.ms, duration: 400.ms)
                    .slideX(begin: -0.1, end: 0),

                const SizedBox(height: 20),

                // Height Section
                Row(
                      children: [
                        if (_selectedHeightUnit == HeightUnit.cm)
                          Expanded(
                            child: _buildInputField(
                              controller: _heightCmController,
                              label: 'Height',
                              hint: 'cm',
                              icon: Icons.height_rounded,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: false,
                                  ),
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Required';
                                }
                                final height = int.tryParse(value);
                                if (height == null) {
                                  return 'Invalid';
                                }
                                if (height < 100 || height > 250) {
                                  return '100-250 cm';
                                }
                                return null;
                              },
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
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Required';
                                }
                                final feet = int.tryParse(value);
                                if (feet == null) {
                                  return 'Invalid';
                                }
                                if (feet < 3 || feet > 8) {
                                  return '3-8 ft';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: _buildInputField(
                              controller: _inchesController,
                              label: '',
                              hint: 'inches',
                              icon: Icons.straighten,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Required';
                                }
                                final inches = int.tryParse(value);
                                if (inches == null) {
                                  return 'Invalid';
                                }
                                if (inches < 0 || inches > 11) {
                                  return '0-11 in';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                        const SizedBox(width: 12),
                        // Unit toggle button
                        Padding(
                          padding: const EdgeInsets.only(top: 24),
                          child: ToggleButtons(
                            isSelected: [
                              _selectedHeightUnit == HeightUnit.cm,
                              _selectedHeightUnit == HeightUnit.feetInches,
                            ],
                            onPressed: (index) {
                              _toggleHeightUnit();
                            },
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
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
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
                                padding: const EdgeInsets.symmetric(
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
                    )
                    .animate()
                    .fadeIn(delay: 500.ms, duration: 400.ms)
                    .slideX(begin: -0.1, end: 0),

                const SizedBox(height: 20),

                // Weight Section — optional
                _buildInputField(
                      controller: _weightController,
                      label: 'Weight (Optional)',
                      hint: 'kg',
                      icon: Icons.monitor_weight_outlined,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'^\d+\.?\d{0,1}'),
                        ),
                      ],
                    )
                    .animate()
                    .fadeIn(delay: 600.ms, duration: 400.ms)
                    .slideX(begin: -0.1, end: 0),

                const SizedBox(height: 24),

                // Privacy note
                Container(
                  padding: const EdgeInsets.all(16),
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
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Profile info is stored on your device. Cloud backup is optional and can be managed in Settings.',
                          style: AppTypography.bodySmall.copyWith(
                            color: context.colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ).animate().fadeIn(delay: 500.ms, duration: 400.ms),

                const SizedBox(height: 40),

                // Continue Button
                SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _saveAndContinue,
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
                                  Text('Continue'),
                                  SizedBox(width: 8),
                                  Icon(Icons.arrow_forward_rounded, size: 20),
                                ],
                              ),
                      ),
                    )
                    .animate()
                    .fadeIn(delay: 600.ms, duration: 400.ms)
                    .slideY(begin: 0.2, end: 0),
              ],
            ),
          ),
        ),
      ),
    );
  }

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
        Text(label, style: AppTypography.labelLarge),
        const SizedBox(height: 8),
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
          hint: Text(hint),
          items: items.map((item) {
            return DropdownMenuItem(value: item, child: Text(item));
          }).toList(),
          onChanged: onChanged,
          decoration: InputDecoration(
            prefixIcon: Icon(Icons.wc_rounded, color: context.colors.textTertiary),
          ),
          style: AppTypography.bodyLarge,
        ),
      ],
    );
  }
}
