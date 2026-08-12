import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/editorial_ui.dart';
import '../../../models/clothing_item.dart';
import '../../../models/outfit.dart';
import '../../../services/analytics_service.dart';
import '../../../services/database_service.dart';
import '../application/studio_controller.dart';
import 'studio_screen.dart';

class CreateScreen extends ConsumerStatefulWidget {
  const CreateScreen({super.key});

  @override
  ConsumerState<CreateScreen> createState() => _CreateScreenState();
}

class _CreateScreenState extends ConsumerState<CreateScreen> {
  bool _restored = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_restored) {
      _restored = true;
      Future.microtask(
        () => ref.read(studioControllerProvider.notifier).restoreDraft(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final studio = ref.watch(studioControllerProvider);
    final outfits = DatabaseService.getAllOutfits()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final hasDraft = studio.items.isNotEmpty;

    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: EditorialHeader(
              eyebrow: 'Outfit studio',
              title: 'Make a look\nyou feel like.',
              subtitle:
                  'Start with your instinct. Your stylist can step in whenever you want a second opinion.',
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
            sliver: SliverList.list(
              children: [
                if (hasDraft) ...[
                  _ContinueDraftCard(
                    state: studio,
                    onContinue: () => _openStudio('continue'),
                    onStartOver: _confirmStartOver,
                  ),
                  const SizedBox(height: 16),
                ],
                _PrimaryCreateCard(onTap: _chooseAnchor),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _CompactCreateCard(
                        icon: Icons.add,
                        title: 'Empty canvas',
                        subtitle: 'Build it your way',
                        onTap: _startBlank,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _CompactCreateCard(
                        icon: Symbols.auto_awesome,
                        title: 'Help me decide',
                        subtitle: 'A starting point from AI',
                        onTap: () => _openHelpMeDecide(),
                      ),
                    ),
                  ],
                ),
                if (outfits.isNotEmpty) ...[
                  const SizedBox(height: 30),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Recent inspiration',
                        style: AppTypography.titleLarge,
                      ),
                      Text(
                        'YOUR LOOKS',
                        style: AppTypography.labelMedium.copyWith(
                          color: context.colors.textTertiary,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 142,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: outfits.take(6).length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (_, index) => _RecentLookCard(
                        outfit: outfits[index],
                        onTap: () async {
                          await ref
                              .read(studioControllerProvider.notifier)
                              .loadOutfit(outfits[index]);
                          if (mounted) await _openStudio('edit_look');
                        },
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _chooseAnchor() async {
    final items = DatabaseService.getAvailableItems();
    if (items.isEmpty) {
      context.showSnackBarNow(
        const SnackBar(content: Text('Add a garment to your wardrobe first.')),
      );
      return;
    }
    final selected = await showModalBottomSheet<ClothingItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.background,
      builder: (_) => _AnchorPicker(items: items),
    );
    if (selected == null || !mounted) return;
    await ref
        .read(studioControllerProvider.notifier)
        .startFresh(anchor: selected);
    await AnalyticsService.trackStudioAnchorSelected(
      slot: selected.category.name,
      category: selected.category.label,
    );
    if (mounted) await _openStudio('style_item');
  }

  Future<void> _startBlank() async {
    if (ref.read(studioControllerProvider).items.isNotEmpty) {
      final confirmed = await _confirmDiscardDialog();
      if (!confirmed) return;
    }
    await ref.read(studioControllerProvider.notifier).startFresh();
    if (mounted) await _openStudio('blank');
  }

  Future<void> _confirmStartOver() async {
    if (!await _confirmDiscardDialog()) return;
    await AnalyticsService.trackStudioDraftDiscarded();
    await ref.read(studioControllerProvider.notifier).startFresh();
    if (mounted) await _openStudio('blank');
  }

  Future<bool> _confirmDiscardDialog() async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Start a new look?'),
            content: const Text('Your current draft will be cleared.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep draft'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Start over'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _openStudio(String entryPoint) async {
    await AnalyticsService.trackStudioOpened(
      entryPoint: entryPoint,
      wardrobeSize: DatabaseService.getClothingItemsCount(),
    );
    if (!mounted) return;
    if (entryPoint == 'continue') {
      await AnalyticsService.trackStudioDraftResumed();
    }
    if (!mounted) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const StudioScreen()));
    if (mounted) setState(() {});
  }

  Future<void> _openHelpMeDecide() async {
    await ref.read(studioControllerProvider.notifier).startFresh();
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const StudioScreen(openHelpMeDecide: true),
      ),
    );
    if (mounted) setState(() {});
  }
}

class _PrimaryCreateCard extends StatelessWidget {
  final VoidCallback onTap;
  const _PrimaryCreateCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return PaperCard(
      onTap: onTap,
      color: AppColors.moss,
      padding: const EdgeInsets.all(22),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'STYLE AN ITEM',
                  style: AppTypography.labelMedium.copyWith(
                    color: AppColors.butter,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Pick what you want\nto wear first.',
                  style: AppTypography.editorialMedium.copyWith(
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'We’ll build the rest around it.',
                  style: AppTypography.bodyMedium.copyWith(
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 58,
            height: 58,
            decoration: const BoxDecoration(
              color: AppColors.butter,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.arrow_forward, color: Color(0xFF413917)),
          ),
        ],
      ),
    );
  }
}

class _CompactCreateCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _CompactCreateCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return PaperCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.coral),
          const SizedBox(height: 18),
          Text(title, style: AppTypography.titleMedium),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: AppTypography.bodySmall.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ContinueDraftCard extends StatelessWidget {
  final StudioState state;
  final VoidCallback onContinue;
  final VoidCallback onStartOver;

  const _ContinueDraftCard({
    required this.state,
    required this.onContinue,
    required this.onStartOver,
  });

  @override
  Widget build(BuildContext context) {
    return PaperCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          _MiniComposition(itemIds: state.items.values.toList()),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Continue your look', style: AppTypography.titleLarge),
                const SizedBox(height: 4),
                Text(
                  '${state.items.length} piece${state.items.length == 1 ? '' : 's'} waiting',
                  style: AppTypography.bodySmall.copyWith(
                    color: context.colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    ElevatedButton(
                      onPressed: onContinue,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                      ),
                      child: const Text('Continue'),
                    ),
                    TextButton(
                      onPressed: onStartOver,
                      child: const Text('New'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniComposition extends StatelessWidget {
  final List<String> itemIds;
  const _MiniComposition({required this.itemIds});

  @override
  Widget build(BuildContext context) {
    final items = itemIds
        .map(DatabaseService.getClothingItem)
        .whereType<ClothingItem>()
        .take(3)
        .toList();
    return SizedBox(
      width: 90,
      height: 112,
      child: Stack(
        children: [
          for (var i = 0; i < items.length; i++)
            Positioned(
              left: i * 17,
              top: i * 8,
              child: Container(
                width: 58,
                height: 88,
                decoration: BoxDecoration(
                  color: context.colors.surfaceLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.colors.surfaceBorder),
                  image: File(items[i].imagePath).existsSync()
                      ? DecorationImage(
                          image: FileImage(File(items[i].imagePath)),
                          fit: BoxFit.contain,
                        )
                      : null,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RecentLookCard extends StatelessWidget {
  final Outfit outfit;
  final VoidCallback onTap;
  const _RecentLookCard({required this.outfit, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 112,
      child: PaperCard(
        onTap: onTap,
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            Expanded(child: _MiniComposition(itemIds: outfit.itemIds)),
            Text(
              outfit.name ?? outfit.occasion.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.labelMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _AnchorPicker extends StatefulWidget {
  final List<ClothingItem> items;
  const _AnchorPicker({required this.items});

  @override
  State<_AnchorPicker> createState() => _AnchorPickerState();
}

class _AnchorPickerState extends State<_AnchorPicker> {
  String query = '';

  @override
  Widget build(BuildContext context) {
    final filtered = widget.items.where((item) {
      final text =
          '${item.category.label} ${item.brand ?? ''} ${item.notes ?? ''}'
              .toLowerCase();
      return text.contains(query.toLowerCase());
    }).toList();
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.82,
        child: Column(
          children: [
            const EditorialHeader(
              eyebrow: 'Start here',
              title: 'What do you want\nto wear?',
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                onChanged: (value) => setState(() => query = value),
                decoration: const InputDecoration(
                  hintText: 'Search your wardrobe',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  childAspectRatio: 0.68,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                ),
                itemCount: filtered.length,
                itemBuilder: (_, index) {
                  final item = filtered[index];
                  return Semantics(
                    button: true,
                    label: item.category.label,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => Navigator.pop(context, item),
                      child: Container(
                        decoration: BoxDecoration(
                          color: context.colors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: context.colors.surfaceBorder,
                          ),
                        ),
                        child: Column(
                          children: [
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: Image.file(
                                  File(item.imagePath),
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) =>
                                      const Icon(Icons.checkroom),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Text(
                                item.category.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
