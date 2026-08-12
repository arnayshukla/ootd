import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/editorial_ui.dart';
import '../../../models/user_profile.dart';
import '../../../services/analytics_service.dart';
import '../../../services/database_service.dart';
import '../../wardrobe/screens/home_screen.dart';

class ProfileSetupScreen extends ConsumerStatefulWidget {
  final bool isModal;

  const ProfileSetupScreen({super.key, this.isModal = false});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  final _nameController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    setState(() => _isLoading = true);
    try {
      final profile = UserProfile(
        name: _nameController.text.trim(),
        age: 0,
        height: 0,
        weight: 0,
        onboardingComplete: true,
      );
      await DatabaseService.saveUserProfile(profile);
      await AnalyticsService.trackProfileSetupCompleted();
      if (!mounted) return;
      if (widget.isModal) {
        Navigator.pop(context);
      } else {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
          (_) => false,
        );
      }
    } catch (error) {
      if (mounted) {
        context.showSnackBarNow(
          SnackBar(content: Text('Could not continue: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: widget.isModal
          ? AppBar(
              leading: IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            )
          : null,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          children: [
            const EditorialHeader(
              eyebrow: 'MAKE IT YOURS',
              title: 'What should we call you?',
              subtitle:
                  'That is all we need. Your wardrobe—not body measurements—guides styling.',
            ),
            const SizedBox(height: 30),
            PaperCard(
              child: TextField(
                controller: _nameController,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'Name (optional)',
                  hintText: 'Your name',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 54,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _continue,
                child: _isLoading
                    ? const SizedBox.square(
                        dimension: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Open my wardrobe'),
              ),
            ),
            if (widget.isModal) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: _isLoading ? null : () => Navigator.pop(context),
                child: const Text('Not now'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
