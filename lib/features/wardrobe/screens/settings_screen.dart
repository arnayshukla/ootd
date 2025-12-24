import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/database_service.dart';
import '../../onboarding/screens/app_tour_screen.dart';
import 'profile_edit_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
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
                  context,
                  MaterialPageRoute(
                    builder: (_) => ProfileEditScreen(currentProfile: profile),
                  ),
                );
              }
            },
          ),

          const SizedBox(height: 24),

          // App Settings
          Text('Appearance', style: AppTypography.headlineMedium),
          const SizedBox(height: 12),

          _buildSettingTile(
            icon: Icons.notifications_outlined,
            title: 'Notifications',
            subtitle: 'Reminders and alerts',
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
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
              ScaffoldMessenger.of(context).showSnackBar(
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
            subtitle: 'Replay the app tour',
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
              ScaffoldMessenger.of(context).showSnackBar(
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
            subtitle: 'All data stays on your device',
            onTap: () => _showPrivacyInfo(),
          ),

          const SizedBox(height: 24),

          // Danger Zone
          _buildDangerButton(),
        ],
      ),
    );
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
              'All data is stored locally on your device.',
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
        content: const Text(
          '✅ All data stays on your device\n'
          '✅ Image processing is done locally\n'
          '✅ No data collection or tracking\n'
          '✅ Optional AI features (requires internet)\n\n'
          'Your wardrobe is 100% private.',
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

  void _confirmClearData() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Clear All Data?'),
        content: const Text(
          'This will permanently delete all your clothing items and outfits. '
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
                ScaffoldMessenger.of(context).showSnackBar(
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
