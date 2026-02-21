import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/user_profile.dart';
import '../../../services/database_service.dart';

class ProfileEditScreen extends StatefulWidget {
  final UserProfile currentProfile;

  const ProfileEditScreen({super.key, required this.currentProfile});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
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
  void initState() {
    super.initState();
    // Pre-fill with current profile data
    _nameController.text = widget.currentProfile.name;
    _ageController.text = widget.currentProfile.age.toString();
    _weightController.text = widget.currentProfile.weight.toString();
    _selectedGender = widget.currentProfile.gender;
    _selectedHeightUnit = widget.currentProfile.heightUnit;

    // Pre-fill height based on saved unit preference
    if (_selectedHeightUnit == HeightUnit.cm) {
      _heightCmController.text = widget.currentProfile.height
          .round()
          .toString();
    } else {
      // Convert cm to feet and inches
      final totalInches = widget.currentProfile.height / 2.54;
      final feet = (totalInches / 12).floor();
      final inches = (totalInches % 12).round();
      _feetController.text = feet.toString();
      _inchesController.text = inches.toString();
    }
  }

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

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      // Calculate height in cm from appropriate controllers
      double heightInCm;
      if (_selectedHeightUnit == HeightUnit.cm) {
        heightInCm = double.parse(_heightCmController.text);
      } else {
        final feet = int.parse(_feetController.text);
        final inches = int.parse(_inchesController.text);
        heightInCm = (feet * 12 + inches) * 2.54;
      }

      final updatedProfile = widget.currentProfile.copyWith(
        name: _nameController.text.trim(),
        age: int.parse(_ageController.text),
        height: heightInCm,
        weight: double.parse(_weightController.text),
        genderIndex: _selectedGender?.index,
        heightUnitIndex: _selectedHeightUnit.index,
      );

      await DatabaseService.saveUserProfile(updatedProfile);

      if (mounted) {
        context.showSnackBarNow(
          const SnackBar(
            content: Text('Profile updated successfully!'),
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
            content: Text('Error updating profile: $e'),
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
      appBar: AppBar(
        title: const Text('Edit Profile'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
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
                  'Update your information',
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
                            selectedColor: AppColors.textPrimary,
                            fillColor: AppColors.accent,
                            color: AppColors.textSecondary,
                            borderColor: AppColors.surfaceBorder,
                            selectedBorderColor: AppColors.accent,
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

                // Weight Section
                _buildInputField(
                      controller: _weightController,
                      label: 'Weight',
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
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Required';
                        }
                        final weight = double.tryParse(value);
                        if (weight == null || weight < 30 || weight > 300) {
                          return 'Invalid weight';
                        }
                        return null;
                      },
                    )
                    .animate()
                    .fadeIn(delay: 600.ms, duration: 400.ms)
                    .slideX(begin: -0.1, end: 0),

                const SizedBox(height: 16),

                // Privacy Note
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.surfaceBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        color: AppColors.accent,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Profile info is stored on your device. Cloud backup is optional and can be managed in Settings.',
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.textSecondary,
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
                        onPressed: _isLoading ? null : _saveProfile,
                        child: _isLoading
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.textPrimary,
                                ),
                              )
                            : const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text('Save Changes'),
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
            prefixIcon: Icon(icon, color: AppColors.textTertiary),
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
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.wc_rounded, color: AppColors.textTertiary),
          ),
          style: AppTypography.bodyLarge,
        ),
      ],
    );
  }
}
