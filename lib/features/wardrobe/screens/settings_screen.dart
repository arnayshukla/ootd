import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/config/api_config.dart';
import '../../../services/analytics_service.dart';
import '../../../services/database_service.dart';
import '../../../services/sync_service.dart';
import '../../../services/tour_service.dart';
import '../../onboarding/screens/app_tour_screen.dart';
import 'profile_edit_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _cloudSyncEnabled = false;
  bool _imageBackupEnabled = false;
  bool _analyticsEnabled = true;
  // ignore: unused_field
  bool _isRecovering = false;
  final _emailController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadSyncSettings();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndShowBackupPrompt();
    });
  }

  void _checkAndShowBackupPrompt() {
    final alreadyShown =
        SyncService.preferences?.toJson()['backupPromptShown'] as bool? ??
        false;
    if (alreadyShown) return;
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Auto-backup is on'),
        content: const Text(
          'We automatically back up your wardrobe so you never lose it.\n\n'
          'Only your cropped wardrobe images are saved \u2014 never your original photos.',
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await SyncService.setCloudSyncEnabled(false);
              await SyncService.setImageBackupEnabled(false);
              await SyncService.markBackupPromptShown();
              if (mounted) setState(_loadSyncSettings);
            },
            child: const Text('Turn off'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await SyncService.markBackupPromptShown();
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.accent),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  void _loadSyncSettings() {
    _cloudSyncEnabled = SyncService.isCloudSyncEnabled;
    _imageBackupEnabled = SyncService.isImageBackupEnabled;
    _analyticsEnabled = SyncService.preferences?.analyticsEnabled ?? true;
    _emailController.text = SyncService.recoveryEmail ?? '';
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Profile Settings
          Text('Profile', style: AppTypography.headlineMedium),
          const SizedBox(height: 12),

          _buildSettingTile(
            icon: Icons.person_outline,
            title: 'Edit Profile',
            subtitle: 'Update your personal information',
            onTap: () async {
              final profile = await DatabaseService.getUserProfile();
              if (profile != null && mounted) {
                Navigator.push(
                  // ignore: use_build_context_synchronously
                  context,
                  MaterialPageRoute(
                    builder: (_) => ProfileEditScreen(currentProfile: profile),
                  ),
                );
              }
            },
          ),

          const SizedBox(height: 24),

          // Cloud Sync Settings
          Text('Cloud Backup', style: AppTypography.headlineMedium),
          const SizedBox(height: 8),
          Text(
            'Optionally backup your data to the cloud',
            style: AppTypography.bodySmall,
          ),
          const SizedBox(height: 12),

          _buildCloudSyncSection(),

          const SizedBox(height: 24),

          // App Settings
          Text('Appearance', style: AppTypography.headlineMedium),
          const SizedBox(height: 12),

          _buildSettingTile(
            icon: Icons.notifications_outlined,
            title: 'Notifications',
            subtitle: 'Reminders and alerts',
            onTap: () {
              context.showSnackBarNow(
                const SnackBar(content: Text('Notifications coming soon!')),
              );
            },
          ),

          _buildSettingTile(
            icon: Icons.palette_outlined,
            title: 'Theme',
            subtitle: 'Dark mode (default)',
            trailing: const Text('Dark'),
            onTap: () {
              context.showSnackBarNow(
                const SnackBar(
                  content: Text('Theme customization coming soon!'),
                ),
              );
            },
          ),

          const SizedBox(height: 24),

          // Help
          Text('Help', style: AppTypography.headlineMedium),
          const SizedBox(height: 12),

          _buildSettingTile(
            icon: Icons.help_outline,
            title: 'Show Tutorial Again',
            subtitle: 'Replay the interactive app tour',
            onTap: () {
              // Pop back to home screen and start tour
              Navigator.of(context).pop();
              // Small delay to ensure we're back on home screen
              Future.delayed(const Duration(milliseconds: 300), () {
                if (!mounted) return;
                // ignore: use_build_context_synchronously
                TourService.instance.startTour(context, isReplay: true);
              });
            },
          ),

          _buildSettingTile(
            icon: Icons.slideshow_outlined,
            title: 'View Intro Slides',
            subtitle: 'See the original introduction',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AppTourScreen()),
              );
            },
          ),

          const SizedBox(height: 24),

          // Data Management
          Text('Data', style: AppTypography.headlineMedium),
          const SizedBox(height: 12),

          _buildSettingTile(
            icon: Icons.storage_outlined,
            title: 'Storage',
            subtitle: 'Manage app data and cache',
            onTap: () => _showStorageDialog(),
          ),

          _buildSettingTile(
            icon: Icons.download_outlined,
            title: 'Export Data',
            subtitle: 'Backup your wardrobe',
            onTap: () {
              context.showSnackBarNow(
                const SnackBar(content: Text('Export feature coming soon!')),
              );
            },
          ),

          const SizedBox(height: 24),

          // Privacy & Security
          Text('Privacy', style: AppTypography.headlineMedium),
          const SizedBox(height: 12),

          _buildSettingTile(
            icon: Icons.security,
            title: 'Privacy Policy',
            subtitle: _cloudSyncEnabled
                ? 'Data synced to secure cloud'
                : 'All data stays on your device',
            onTap: () => _showPrivacyInfo(),
          ),

          const SizedBox(height: 24),

          // Account Recovery (if sync enabled)
          if (ApiConfig.isConfigured) ...[
            Text('Account', style: AppTypography.headlineMedium),
            const SizedBox(height: 12),
            _buildSettingTile(
              icon: Icons.restore,
              title: 'Recover Account',
              subtitle: 'Restore data from another device',
              onTap: () => _showRecoveryDialog(),
            ),
            const SizedBox(height: 24),
          ],

          // Privacy
          Text('Privacy', style: AppTypography.headlineMedium),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: SwitchListTile(
              secondary: const Icon(Icons.analytics_outlined),
              title: const Text('Share anonymous usage data'),
              subtitle: const Text(
                'Helps us improve the app. No personal or photo data is ever sent.',
              ),
              value: _analyticsEnabled,
              activeThumbColor: AppColors.accent,
              onChanged: (value) async {
                setState(() => _analyticsEnabled = value);
                await SyncService.setAnalyticsEnabled(value);
                if (value) {
                  await AnalyticsService.enable();
                } else {
                  await AnalyticsService.disable();
                }
              },
            ),
          ),

          const SizedBox(height: 24),

          // Danger Zone
          _buildDangerButton(),

          const SizedBox(height: 24),

          // Device ID (for debugging)
          if (SyncService.deviceId.isNotEmpty)
            Center(
              child: Text(
                'Device: ${SyncService.deviceId.substring(0, 8)}...',
                style: AppTypography.bodySmall.copyWith(
                  color: AppColors.textSecondary.withValues(alpha: 0.5),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCloudSyncSection() {
    final lastSync = SyncService.preferences?.lastSyncedAt;
    final isConfigured = ApiConfig.isConfigured;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _cloudSyncEnabled
              ? AppColors.accent.withValues(alpha: 0.3)
              : AppColors.surfaceBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Cloud sync toggle
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Enable Cloud Sync', style: AppTypography.titleMedium),
            subtitle: Text(
              isConfigured
                  ? 'Sync wardrobe and outfits to cloud'
                  : 'Cloud sync not configured',
              style: AppTypography.bodySmall,
            ),
            value: _cloudSyncEnabled,
            onChanged: isConfigured
                ? (value) async {
                    setState(() => _cloudSyncEnabled = value);
                    await SyncService.setCloudSyncEnabled(value);
                    if (value && mounted) {
                      context.showSnackBarNow(
                        const SnackBar(
                          content: Text('Cloud sync enabled! Syncing data...'),
                          backgroundColor: AppColors.success,
                        ),
                      );
                    }
                  }
                : null,
            activeThumbColor: AppColors.accent,
          ),

          if (_cloudSyncEnabled) ...[
            const Divider(height: 24),

            // Image backup toggle
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Backup Images', style: AppTypography.titleMedium),
              subtitle: Text(
                'Only your cropped wardrobe images are backed up — never your original photos.',
                style: AppTypography.bodySmall,
              ),
              value: _imageBackupEnabled,
              onChanged: (value) async {
                setState(() => _imageBackupEnabled = value);
                await SyncService.setImageBackupEnabled(value);
              },
              activeThumbColor: AppColors.accent,
            ),

            const Divider(height: 24),

            // Recovery email
            Text('Recovery Email (Optional)', style: AppTypography.labelLarge),
            const SizedBox(height: 8),
            TextField(
              controller: _emailController,
              decoration: InputDecoration(
                hintText: 'your@email.com',
                hintStyle: AppTypography.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.verified_user, size: 20),
                  onPressed: () {
                    final email = _emailController.text.trim();
                    if (email.isEmpty) {
                      _removeRecoveryEmail();
                    } else {
                      _showOtpVerificationDialog(
                        email: email,
                        purpose: 'set_email',
                        onVerified: () async {
                          await SyncService.setRecoveryEmail(email);
                          if (mounted) {
                            context.showSnackBarNow(
                              const SnackBar(
                                content: Text(
                                  'Recovery email verified and saved',
                                ),
                                backgroundColor: AppColors.success,
                              ),
                            );
                          }
                        },
                      );
                    }
                  },
                ),
              ),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 8),
            Text(
              'Add an email to recover your data if you change devices',
              style: AppTypography.bodySmall,
            ),

            if (lastSync != null) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Icon(Icons.check_circle, size: 16, color: AppColors.success),
                  const SizedBox(width: 8),
                  Text(
                    'Last synced: ${_formatDate(lastSync)}',
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.success,
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 16),

            // Manual sync button
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  SyncService.syncAll();
                  context.showSnackBarNow(
                    const SnackBar(
                      content: Text('Syncing data in background...'),
                    ),
                  );
                },
                icon: const Icon(Icons.sync),
                label: const Text('Sync Now'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${date.day}/${date.month}/${date.year}';
  }

  Widget _buildSettingTile({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: AppColors.accent, size: 24),
      ),
      title: Text(title, style: AppTypography.titleMedium),
      subtitle: Text(subtitle, style: AppTypography.bodySmall),
      trailing: trailing ?? const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }

  Widget _buildDangerButton() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppColors.error),
              const SizedBox(width: 8),
              Text('Danger Zone', style: AppTypography.titleMedium),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _confirmClearData,
              icon: const Icon(Icons.delete_forever),
              label: const Text('Clear All Data'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: BorderSide(color: AppColors.error),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showStorageDialog() {
    final itemCount = DatabaseService.getClothingItemsCount();
    final outfitCount = DatabaseService.getAllOutfits().length;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Storage Info'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Clothing Items: $itemCount', style: AppTypography.bodyLarge),
            const SizedBox(height: 8),
            Text('Saved Outfits: $outfitCount', style: AppTypography.bodyLarge),
            const SizedBox(height: 16),
            Text(
              _cloudSyncEnabled
                  ? 'Data is stored locally and synced to cloud.'
                  : 'All data is stored locally on your device.',
              style: AppTypography.bodySmall,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showPrivacyInfo() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Privacy First'),
        content: Text(
          _cloudSyncEnabled
              ? '✅ Data synced to secure servers\n'
                    '✅ End-to-end encrypted\n'
                    '✅ You control what gets synced\n'
                    '✅ Delete anytime from cloud\n\n'
                    'Cloud sync is optional. Disable it in settings to keep all data local.'
              : '✅ Wardrobe data stays on your device\n'
                    '✅ Outfit suggestions require internet (AI)\n'
                    '✅ No personal data is collected or sold\n'
                    '✅ You can enable optional cloud backup in settings\n\n'
                    'Your wardrobe is private by default.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  void _removeRecoveryEmail() async {
    await SyncService.setRecoveryEmail(null);
    _emailController.clear();
    if (mounted) {
      context.showSnackBarNow(
        const SnackBar(
          content: Text('Recovery email removed'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  /// Multi-step OTP verification dialog.
  /// Step 1: Send OTP → Step 2: Enter code → Step 3: Verify → onVerified callback
  void _showOtpVerificationDialog({
    required String email,
    required String purpose,
    required VoidCallback onVerified,
  }) {
    final otpController = TextEditingController();
    bool isSending = false;
    bool isVerifying = false;
    bool otpSent = false;
    String? errorMessage;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          return AlertDialog(
            backgroundColor: AppColors.surface,
            title: Text(otpSent ? 'Enter Verification Code' : 'Verify Email'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!otpSent) ...[
                  Text(
                    'We will send a 6-digit verification code to:',
                    style: AppTypography.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    email,
                    style: AppTypography.labelLarge.copyWith(
                      color: AppColors.accent,
                    ),
                  ),
                  if (isSending) ...[
                    const SizedBox(height: 16),
                    const Center(child: CircularProgressIndicator()),
                  ],
                ] else ...[
                  Text(
                    'Enter the 6-digit code sent to $email',
                    style: AppTypography.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: otpController,
                    decoration: InputDecoration(
                      hintText: '000000',
                      filled: true,
                      fillColor: AppColors.surfaceLight,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    textAlign: TextAlign.center,
                    style: AppTypography.titleLarge,
                    autofocus: true,
                  ),
                  if (isVerifying) ...[
                    const SizedBox(height: 8),
                    const Center(child: CircularProgressIndicator()),
                  ],
                ],
                if (errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    errorMessage!,
                    style: AppTypography.bodySmall.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              if (!otpSent)
                TextButton(
                  onPressed: isSending
                      ? null
                      : () async {
                          setDialogState(() {
                            isSending = true;
                            errorMessage = null;
                          });

                          final success = await SyncService.sendOtp(
                            email,
                            purpose: purpose,
                          );

                          setDialogState(() {
                            isSending = false;
                            if (success) {
                              otpSent = true;
                            } else {
                              errorMessage =
                                  'Failed to send code. Please try again.';
                            }
                          });
                        },
                  child: const Text('Send Code'),
                )
              else ...[
                TextButton(
                  onPressed: isSending
                      ? null
                      : () async {
                          setDialogState(() {
                            isSending = true;
                            errorMessage = null;
                          });

                          final success = await SyncService.sendOtp(
                            email,
                            purpose: purpose,
                          );

                          setDialogState(() {
                            isSending = false;
                            if (success) {
                              errorMessage = null;
                              otpController.clear();
                            } else {
                              errorMessage = 'Failed to resend code.';
                            }
                          });
                        },
                  child: const Text('Resend'),
                ),
                TextButton(
                  onPressed: isVerifying
                      ? null
                      : () async {
                          final otp = otpController.text.trim();
                          if (otp.length != 6) {
                            setDialogState(() {
                              errorMessage = 'Please enter the 6-digit code.';
                            });
                            return;
                          }

                          setDialogState(() {
                            isVerifying = true;
                            errorMessage = null;
                          });

                          final result = await SyncService.verifyOtp(
                            email,
                            otp,
                            purpose: purpose,
                          );

                          setDialogState(() => isVerifying = false);

                          if (result != null && result['success'] == true) {
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext);
                            }
                            onVerified();
                          } else {
                            final code = result?['code'] as String?;
                            if (code == 'OTP_MAX_ATTEMPTS') {
                              setDialogState(() {
                                errorMessage =
                                    'Too many attempts. Please request a new code.';
                                otpSent = false;
                              });
                            } else {
                              final remaining =
                                  result?['attemptsRemaining'] as int?;
                              setDialogState(() {
                                errorMessage = remaining != null
                                    ? 'Invalid code. $remaining attempts remaining.'
                                    : 'Invalid code. Please try again.';
                              });
                            }
                          }
                        },
                  child: const Text('Verify'),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  void _showRecoveryDialog() {
    final recoveryEmailController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Recover Account'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enter the email address you used to backup your data:',
              style: AppTypography.bodyMedium,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: recoveryEmailController,
              decoration: InputDecoration(
                hintText: 'your@email.com',
                filled: true,
                fillColor: AppColors.surfaceLight,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              keyboardType: TextInputType.emailAddress,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              final email = recoveryEmailController.text.trim();
              if (email.isEmpty) return;
              Navigator.pop(context);
              _showOtpVerificationDialog(
                email: email,
                purpose: 'recover',
                onVerified: () async {
                  setState(() => _isRecovering = true);
                  final deviceId = await SyncService.recoverByEmail(email);
                  setState(() => _isRecovering = false);

                  if (deviceId != null) {
                    _showRecoveryConfirmation(deviceId);
                  } else {
                    if (mounted) {
                      // ignore: use_build_context_synchronously
                      context.showSnackBarNow(
                        const SnackBar(
                          content: Text('No account found with this email'),
                          backgroundColor: AppColors.error,
                        ),
                      );
                    }
                  }
                },
              );
            },
            child: const Text('Next'),
          ),
        ],
      ),
    );
  }

  void _showRecoveryConfirmation(String deviceId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Account Found!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'We found your account. Would you like to restore your data?',
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning, color: AppColors.warning, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This will replace your current local data.',
                      style: AppTypography.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _performRestore(deviceId);
            },
            child: const Text('Restore'),
          ),
        ],
      ),
    );
  }

  Future<void> _performRestore(String deviceId) async {
    // Show progress dialog
    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Restoring Data'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Downloading your wardrobe...'),
            ],
          ),
        ),
      ),
    );

    // Perform restore
    final appDir = await getApplicationDocumentsDirectory();
    final imageDir = '${appDir.path}/wardrobe_images';

    final result = await SyncService.restoreWithDeviceId(
      deviceId,
      imageDirectory: imageDir,
    );

    // Close progress dialog and show result
    if (mounted) {
      Navigator.pop(context); // Close progress dialog
      _showRestoreResult(result);
    }
  }

  void _showRestoreResult(Map<String, dynamic> result) {
    final success = result['success'] as bool? ?? false;
    final itemsRestored = result['itemsRestored'] as int? ?? 0;
    final outfitsRestored = result['outfitsRestored'] as int? ?? 0;
    final imagesDownloaded = result['imagesDownloaded'] as int? ?? 0;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(success ? 'Restore Complete!' : 'Restore Failed'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (success) ...[
              _buildResultRow(Icons.checkroom, '$itemsRestored items restored'),
              const SizedBox(height: 8),
              _buildResultRow(Icons.style, '$outfitsRestored outfits restored'),
              const SizedBox(height: 8),
              _buildResultRow(
                Icons.image,
                '$imagesDownloaded images downloaded',
              ),
            ] else ...[
              const Text('Failed to restore your data. Please try again.'),
            ],
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              if (success) {
                // Reload settings and go back to wardrobe
                setState(() {
                  _loadSyncSettings();
                });
                Navigator.of(context).popUntil((route) => route.isFirst);
              }
            },
            child: Text(success ? 'Done' : 'OK'),
          ),
        ],
      ),
    );
  }

  Widget _buildResultRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppColors.accent),
        const SizedBox(width: 8),
        Text(text, style: AppTypography.bodyMedium),
      ],
    );
  }

  void _confirmClearData() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Clear All Data?'),
        content: Text(
          _cloudSyncEnabled
              ? 'This will permanently delete all your local data. '
                    'Your cloud backup will remain intact.'
              : 'This will permanently delete all your clothing items and outfits. '
                    'This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              await DatabaseService.clearAllData();
              if (context.mounted) {
                Navigator.pop(context); // Close dialog
                Navigator.of(
                  context,
                ).popUntil((route) => route.isFirst); // Return to root
                context.showSnackBarNow(
                  const SnackBar(
                    content: Text('All data cleared successfully'),
                    backgroundColor: AppColors.success,
                  ),
                );
              }
            },
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Delete All'),
          ),
        ],
      ),
    );
  }
}
